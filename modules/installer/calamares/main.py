"""Small Calamares job adapter: native UI/storage, pinned desktop deployment."""
import gettext
import json
from datetime import datetime
import logging
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile

import libcalamares

engine_path = "@installerEnginePath@"
if Path(engine_path).is_absolute():
    sys.path.insert(0, engine_path)

from installer_engine import Installer, REMOTE_UNLOCK_HARDWARE, REMOTE_UNLOCK_PROVISION


logger = logging.getLogger("desktop-installer")


def _(message):
    # Resolve the current UI language on each call, including after switching it.
    return gettext.translation(
        "desktop-installer", localedir=Path(__file__).parent / "locale",
        languages=libcalamares.utils.gettext_languages(), fallback=True,
    ).gettext(message)


def host(*args, input=None, capture=False, stream=False):
    # Use Calamares' existing Polkit environment; never put secrets in arguments.
    logger.warning("Desktop installer: running %s", Path(str(args[0])).name)
    if stream:
        if input is not None or capture:
            raise ValueError("Streaming commands must not receive input or capture output")
        # A callback is required to enable Calamares' live output processing.
        # Only opt in for commands without secret input or echoed configuration.
        command = ["pkexec", *map(str, args)]
        # Retain complete output independently of Calamares/journal verbosity
        # and rate limiting. mkstemp creates a private (0600) log file.
        with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8",
                                         prefix="desktop-install-", suffix=".log",
                                         delete=False) as log:
            logger.warning("Desktop installer: diagnostics saved to %s", log.name)

            def report_output(line):
                log.write(str(line) + "\n")
                log.flush()
                libcalamares.utils.debug(line)

            try:
                return libcalamares.utils.host_env_process_output(
                    command, report_output, "", 0,
                )
            except subprocess.CalledProcessError as error:
                # Calamares may omit the command in its exception.
                error.cmd = command
                error.diagnostics_path = log.name
                raise
    return subprocess.run(
        ["pkexec", *map(str, args)], input=input, text=True, check=True,
        # Inherited streams retain diagnostics, but do not feed the UI log.
        stdout=subprocess.PIPE if capture else None,
    )


def progress(value):
    libcalamares.job.setprogress(value)


def install_progress(line, phases, context):
    prefix = "MY_OS_INSTALL_PROGRESS "
    if not line.startswith(prefix):
        return False
    try:
        record = json.loads(line[len(prefix):])
    except ValueError:
        return False
    if not isinstance(record, dict):
        return False
    phase = record.get("phase")
    fraction = record.get("fraction")
    if (not isinstance(phase, str) or phase not in phases
            or type(fraction) not in (int, float) or not 0 <= fraction <= 1):
        return False
    context["phase"] = {
        "prepare": _("Preparing target configuration"),
        "install": _("System installation"),
        "finalize": _("Preserving initial system generation"),
        "models": _("Copying model weights"),
        "maps": _("Copying offline maps"),
    }[phase]
    phase_progress(phases, phase, fraction)
    return phase


def phase_progress(phases, phase, fraction):
    phases[phase] = max(phases[phase], fraction)
    total = sum(phases.values()) / len(phases)
    if total < 1:
        progress(total)


class StoreCopyProgress:
    """Best-effort estimate from Nix's local copy batch, not bytes or time."""

    def __init__(self, report, estimated_total=0):
        self.report = report
        self.total = estimated_total
        self.paths = set()
        self.fraction = 0

    def observe(self, line):
        line = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", line).strip()
        batch = re.fullmatch(r"copying ([0-9]{1,10}) paths?\.{0,3}", line)
        if batch:
            self.total = int(batch[1])
            self.paths.clear()
        path = re.fullmatch(r"copying path '(/nix/store/[^']+)'(?: from '[^']+')? to 'local'\.{0,3}", line)
        if not path or not self.total:
            return
        self.paths.add(path[1])
        fraction = min(0.99, len(self.paths) / self.total)
        if fraction > self.fraction:
            self.fraction = fraction
            self.report(fraction)


def debug(message):
    libcalamares.utils.debug(message)


installer = Installer(lambda *args, **kwargs: host(*args, **kwargs), progress, debug, _, ("pkexec",))


def ssh_choices(gs):
    selected = {item.strip() for item in (gs.value("packagechooser_ssh") or "").split(",") if item.strip()}
    if not selected <= {"ssh", "initramfs"}:
        raise ValueError(_("Invalid SSH access selection."))
    return selected


def model_choices(gs, catalog):
    selected = {item.strip() for item in (gs.value("packagechooser_models") or "").split(",") if item.strip()}
    if not selected <= catalog.keys():
        raise ValueError(_("Invalid model selection."))
    return sorted(selected)


def copy_maps_selected(gs, with_maps):
    selection = gs.value("packagechooser_maps")
    if not selection:
        return False
    if selection != "copy" or not with_maps:
        raise ValueError(_("Invalid offline map selection."))
    return True


def validate_selection(gs, model_catalog=None, with_maps=False):
    ssh_choices(gs)
    model_choices(gs, model_catalog or {})
    copy_maps_selected(gs, with_maps)
    if gs.value("firmwareType") != "efi":
        raise ValueError(_("Boot the USB drive in UEFI mode; disable Secure Boot."))
    choices = gs.value("partitionChoices") or {}
    if choices.get("install") != "erase" or choices.get("swap") != "none":
        raise ValueError(_("For this image: erase the entire SSD and select no swap."))
    # Encryption is optional; Calamares validates matching, nonempty passphrases
    # in the partition UI. Do not impose a different policy during installation.
    username = gs.value("username") or ""
    if not re.fullmatch(r"[a-z][a-z0-9_-]{0,30}", username) or username in {
        "root", "gufo", "nixos", "nobody", "daemon", "sshd",
    }:
        raise ValueError(_("Invalid or reserved username."))
    # The native users module enforces the configured password requirements.
    if gs.value("autoLoginUser"):
        raise ValueError(_("Automatic login is disabled for this image."))


def validate_mounts(gs):
    partitions = gs.value("partitions") or []
    roots = [p for p in partitions if p.get("mountPoint") == "/"]
    boots = [p for p in partitions if p.get("mountPoint") == "/boot"]
    if len(roots) != 1:
        raise ValueError(_("Exactly one root partition is required."))
    if "initramfs" in ssh_choices(gs) and roots[0].get("fsName") not in {"luks", "luks2"}:
        raise ValueError(_("Initramfs SSH requires an encrypted root partition."))
    if len(boots) != 1 or boots[0].get("fs") != "fat32" or boots[0].get("fsName") in {"luks", "luks2"}:
        raise ValueError(_("/boot must be an unencrypted EFI/FAT32 partition."))
    if any(p.get("fs") == "linuxswap" for p in partitions):
        raise ValueError(_("This image does not support swap."))
    root = Path(gs.value("rootMountPoint") or "")
    if not root.is_absolute() or root == Path("/"):
        raise ValueError(_("Invalid installation mount point."))
    host("mountpoint", "-q", root)
    host("mountpoint", "-q", root / "boot")
    return root


def identity(gs):
    layouts = []
    for layout_key, variant_key in [("keyboardLayout", "keyboardVariant"),
                                    ("keyboardAdditionalLayout", "keyboardAdditionalVariant")]:
        layout = gs.value(layout_key)
        variant = gs.value(variant_key)
        if layout:
            selection = f"{layout}:{variant}" if variant else layout
            if selection not in layouts:
                layouts.append(selection)
    hostname = gs.value("hostname")
    if not isinstance(hostname, str) or not hostname.strip():
        raise ValueError(_("Calamares did not provide a hostname."))
    locale = gs.value("localeConf") or {}
    return {
        "username": gs.value("username"),
        "fullname": gs.value("fullname") or "",
        "hostname": hostname,
        "timezone": "/".join(filter(None, [gs.value("locationRegion"), gs.value("locationZone")])) or "Europe/Berlin",
        "locale": (locale.get("LANG") or "de_DE.UTF-8").split("/")[0],
        "keyboardLayouts": layouts or ["de"],
    }


def deploy(gs, config, context=None):
    context = context if context is not None else {}
    context["phase"] = _("Checking target mounts")
    root = validate_mounts(gs)
    plan = identity(gs) | {
        "version": 1,
        "guestIntegration": "spice" if gs.value("packagechooser_spice") == "spice" else None,
        "ssh": sorted(ssh_choices(gs)),
        "aiModels": model_choices(gs, config.get("modelCatalog", {})),
        "copyOfflineMaps": copy_maps_selected(gs, config.get("withMaps", False)),
    }
    context["phase"] = _("System installation")
    try:
        estimated_total = max(0, int(Path(config["storePathCount"]).read_text()))
    except (KeyError, OSError, ValueError):
        estimated_total = 0
    phases = dict.fromkeys(("prepare", "install", "finalize"), 0)
    if plan["aiModels"]:
        phases["models"] = 0
    if plan["copyOfflineMaps"]:
        phases["maps"] = 0
    store_copy = StoreCopyProgress(lambda fraction: phase_progress(phases, "install", fraction),
                                   estimated_total)
    tracking_copy = False
    with tempfile.TemporaryDirectory(prefix="installer-plan-") as directory:
        path = Path(directory) / "plan.yaml"
        # JSON flow syntax is valid YAML; keep the YAML dependency in the CLI.
        path.write_text(json.dumps(plan), encoding="utf-8")
        command = ["pkexec", "@installerCommand@", "--root", str(root), "--plan", str(path), "--progress-events"]
        with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", prefix="desktop-install-",
                                         suffix=".log", delete=False) as log:
            logger.warning("Desktop installer: diagnostics saved to %s", log.name)
            with subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, text=True, errors="replace") as process:
                try:
                    with process.stdin:
                        process.stdin.write(libcalamares.utils.obscure(gs.value("password")) + "\n")
                except BrokenPipeError:
                    pass
                for line in process.stdout:
                    phase = install_progress(line, phases, context)
                    if phase:
                        tracking_copy = phase == "install"
                        continue
                    if tracking_copy:
                        store_copy.observe(line)
                    log.write(line)
                    log.flush()
                    libcalamares.utils.debug(line.rstrip("\n"))
                code = process.wait()
            if code:
                error = subprocess.CalledProcessError(code, command)
                error.diagnostics_path = log.name
                if code == 20:
                    context["modelsFailed"] = True
                if code == 21:
                    context["mapsFailed"] = True
                raise error
    progress(1.0)


def copy_models(gs, config, context):
    catalog = config.get("modelCatalog", {})
    selected = model_choices(gs, catalog)
    if not selected:
        libcalamares.job.setprogress(1.0)
        return
    context["phase"] = _("Checking target mounts")
    root = validate_mounts(gs)
    return installer.copy_model_weights(root, config, context, [catalog[item] for item in selected])


def pretty_name():
    stage = libcalamares.job.configuration.get("stage")
    if stage == "validate":
        return _("Preflight checks")
    if stage == "models":
        return _("Copy model weights")
    return _("Install NixOS")


def diagnostic_excerpt(path):
    """Best-effort display aid, never a replacement for original output."""
    if not path:
        return ""
    first_error = []
    tail = []
    remaining = 0
    try:
        with open(path, encoding="utf-8", errors="replace") as log:
            for raw in log:
                line = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", raw).rstrip()
                # Bound both individual lines and the displayed context.
                line = line[:500]
                tail = (tail + [line])[-8:]
                if remaining:
                    first_error.append(line)
                    remaining -= 1
                elif not first_error and "error:" in line.lower() and "cannot build" not in line.lower():
                    first_error = [line]
                    remaining = 7
                # Prefer an explicit download error over dependency cascades.
                # This selects text; it does not infer why the download failed.
                if "error:" in line.lower() and "unable to download" in line.lower():
                    return "\n".join(tail[-3:])
    except OSError:
        return ""
    return "\n".join(first_error or tail).strip()


def run():
    context = {"phase": _("Preflight checks")}
    started = datetime.now().astimezone().strftime("%Y-%m-%d %H:%M:%S %z")
    # This stage runs after Calamares' partition and mount jobs, even if the
    # adapter's own validation fails before deployment starts.
    stage = libcalamares.job.configuration.get("stage", "validate")
    installation_started = stage in {"install", "models"}
    try:
        gs = libcalamares.globalstorage
        config = libcalamares.job.configuration
        validate_selection(gs, config.get("modelCatalog", {}), config.get("withMaps", False))
        if stage == "validate" and "initramfs" in ssh_choices(gs):
            host(REMOTE_UNLOCK_HARDWARE, "--help", capture=True)
            host(REMOTE_UNLOCK_PROVISION, "--help", capture=True)
        if stage == "install":
            context["phase"] = _("Preparing system installation")
            deploy(gs, libcalamares.job.configuration, context)
        elif stage == "models":
            context["phase"] = _("Copying model weights")
            copy_models(gs, libcalamares.job.configuration, context)
        elif stage != "validate":
            raise ValueError(_("Invalid installer stage."))
        return None
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        # Never log exception repr, command arguments, stdin or traceback:
        # subprocess exceptions and paths may contain sensitive information.
        if isinstance(error, ValueError):
            detail = str(error)
        elif isinstance(error, subprocess.CalledProcessError):
            command = error.cmd
            program = Path(str(command[0])).name if isinstance(command, (list, tuple)) and command else _("Subprocess")
            if program == "pkexec" and len(command) > 1:
                program = Path(str(command[1])).name
            # Only expose names of commands used by this adapter.
            if program not in {"mountpoint", "mkdir", "cp", "chmod", "install", "tee",
                               "nixos-generate-config", "mkpasswd", "unshare", "nixos-install", "nixos-enter"}:
                program = _("Subprocess")
            if program in {"unshare", "nixos-install"}:
                # An exit code alone cannot distinguish the wrapper from its
                # child. Report the operation, not an invented root cause.
                detail = _("System installation command failed (exit code {code}).").format(code=error.returncode)
            else:
                detail = _("{program} failed (exit code {code}).").format(program=program, code=error.returncode)
        else:
            detail = _("Operating system error (errno {errno}).").format(errno=error.errno)
        phase = context["phase"]
        logger.error("Desktop installer: %s: %s", phase, detail)
        state = (
            _("NixOS has already been installed; offline map copying is incomplete. Do not reformat to retry.")
            if context.get("mapsFailed") else
            _("NixOS has already been installed; model copying is incomplete. Do not reinstall or format the disk to retry the model copy.")
            if stage == "models" or context.get("modelsFailed") else
            _("The target disk has already been partitioned; installation is incomplete. Do not reinstall or format again without checking the disk first.")
            if installation_started else
            _("Preflight checks failed before partitioning.")
        )
        if context.get("mapsFailed"):
            title = _("Offline map copying failed")
        elif stage == "models" or context.get("modelsFailed"):
            title = _("Model copying failed")
        else:
            title = _("NixOS installation failed")
        diagnostics_path = getattr(error, "diagnostics_path", None)
        excerpt = diagnostic_excerpt(diagnostics_path)
        original_error = (
            _("Original error excerpt (full output in the log):") + "\n" + excerpt + "\n\n"
            if excerpt else ""
        )
        diagnostics = (
            f"less {shlex.quote(diagnostics_path)}"
            if diagnostics_path else
            f"sudo journalctl -b --since '{started}' --no-pager"
        )
        return (title,
                 _("Phase: {phase}. {detail}").format(phase=phase, detail=detail) + f"\n\n{state}\n\n" +
                 original_error +
                _("Original diagnostics: Calamares output or in the live terminal:") + "\n" +
                diagnostics + "\n\n" +
                _("Check the first error before subsequent errors. Review logs for sensitive data before sharing; no automatic upload."))
