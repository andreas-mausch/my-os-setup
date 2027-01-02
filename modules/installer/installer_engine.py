"""Installation into an already mounted target, independent of any UI."""
import configparser
import gettext
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile
import time
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

REMOTE_UNLOCK_HARDWARE = "@remoteUnlockHardware@"
REMOTE_UNLOCK_PROVISION = "@remoteUnlockProvision@"
HARDWARE_GENERATOR = "@hardwareGenerator@"

NM_PROFILE_DIR = Path("/etc/NetworkManager/system-connections")
NM_LIVE_DIRS = (Path("/run/NetworkManager/system-connections"), NM_PROFILE_DIR)


def carry_live_wifi(host, root, report, live_dirs=NM_LIVE_DIRS):
    """Copy active, self-contained Wi-Fi keyfiles without exposing their contents."""
    try:
        active = host("nmcli", "-t", "-f", "UUID,TYPE", "connection", "show", "--active",
                      capture=True, quiet=True).stdout.splitlines()
    except (OSError, subprocess.CalledProcessError):
        report("Could not check live Wi-Fi profiles; reconnect manually if needed.")
        return
    pending = {match[1] for line in active if (match := re.fullmatch(
        r"([0-9a-fA-F-]{36}):(?:802-11-wireless|wifi)", line))}
    if not pending:
        return
    target = root / NM_PROFILE_DIR.relative_to("/")
    for directory in live_dirs:
        for path in directory.glob("*.nmconnection"):
            try:
                data = path.read_bytes()
                profile = configparser.ConfigParser(interpolation=None)
                profile.read_string(data.decode("utf-8"))
                uuid = profile.get("connection", "uuid", fallback="")
                if uuid not in pending:
                    continue
                pending.remove(uuid)
                security = next((profile[s] for s in ("wifi-security", "802-11-wireless-security")
                                 if s in profile), {})
                if ("802-1x" in profile or (security and (
                        security.get("key-mgmt") not in {"wpa-psk", "sae"}
                        or not security.get("psk") or security.get("psk-flags", "0") != "0"))):
                    report("An active Wi-Fi profile has unsupported or unsaved credentials; reconnect manually.")
                    continue
                target.mkdir(parents=True, exist_ok=True, mode=0o700)
                temporary = None
                try:
                    with tempfile.NamedTemporaryFile(dir=target, delete=False) as output:
                        temporary = Path(output.name)
                        output.write(data)
                    os.replace(temporary, target / f"live-wifi-{uuid}.nmconnection")
                finally:
                    if temporary is not None:
                        temporary.unlink(missing_ok=True)
                report("Transferred an active Wi-Fi profile to the installed system.")
            except (OSError, UnicodeError, configparser.Error):
                report("Could not read or save a Wi-Fi profile; reconnect manually if needed.")
        if not pending:
            break
    if pending:
        report("An active Wi-Fi profile has no saved keyfile; reconnect manually.")

def nix_string(value):
    # JSON string escapes are valid here; additionally prevent Nix interpolation.
    return json.dumps(value, ensure_ascii=False).replace("${", "\\${")



class InstallerInputError(ValueError):
    """An actionable message that contains no user-supplied values."""


def keyboard_layouts(value):
    if not isinstance(value, list) or not 1 <= len(value) <= 4 or any(
        not isinstance(item, str) or not re.fullmatch(r"[a-z0-9_]+(?::[a-zA-Z0-9_-]+)?", item)
        for item in value
    ) or len(set(value)) != len(value):
        raise InstallerInputError('"keyboardLayouts" must contain one to four distinct entries (layout or layout:variant).')
    return [item.partition(":")[::2] for item in value]


def has_amdgpu(drm=Path("/sys/class/drm")):
    for card in drm.glob("card*"):
        if re.fullmatch(r"card[0-9]+", card.name):
            if (card / "device/driver").resolve().name == "amdgpu":
                return True
    return False


def local_configuration(installation, spice=False, ssh=False, remote_unlock=False, unlock_wifi=False,
                        amd_monitoring=False):
    layouts = keyboard_layouts(installation["keyboardLayouts"])
    primary, primary_variant = layouts[0]
    desktop = installation.get("variant") != "base"
    xkb = ",".join(f"{layout}-caps" if desktop and not variant and layout in {"eu", "de"}
                   else layout for layout, variant in layouts)
    variants = ",".join(variant for _, variant in layouts) if any(v for _, v in layouts) else ""
    options = "grp:shifts_toggle" if len(layouts) > 1 else ""
    console_variant = f" -variant {shlex.quote(primary_variant)}" if primary_variant else ""
    quoted = {key: nix_string(value) for key, value in installation.items()}
    timezone = quoted["timezone"] if installation.get("variant", "desktop") == "base" else "null"
    home_manager = f'  home-manager.users.{quoted["username"]} = {{ }};\n\n'
    guest_integration = "  services.spice-vdagentd.enable = true;\n\n" if spice else ""
    ssh_access = (
        "  services.openssh.enable = true;\n"
        f'  users.users.{quoted["username"]}.openssh.authorizedKeys.keyFiles = [ ./ssh-authorized-keys ];\n\n'
        if ssh else ""
    )
    if remote_unlock:
        ssh_access += (
            '  my-os-setup.remoteUnlock = {\n'
            '    enable = true;\n'
            '    authorizedKeyFiles = [ ./ssh-authorized-keys ];\n'
            + ('    wifiConfig = "/var/lib/nixos-secrets/initramfs/iwd";\n' if unlock_wifi else '')
            + '  };\n\n'
        )
    monitoring = "  environment.systemPackages = [ pkgs.amdgpu_top ];\n\n" if amd_monitoring else ""
    return f'''# Local settings for this PC. Rebuild with: sudo nixos-rebuild switch
 {{ config, lib, pkgs, ... }}:
{{
  imports = [ ./hardware-configuration.nix{ " ./remote-unlock-hardware.nix" if remote_unlock else ""} ];

  networking.hostName = {quoted["hostname"]};
  time.timeZone = {timezone};
  i18n.defaultLocale = {quoted["locale"]};
  services.xserver.xkb = {{
    layout = {nix_string(xkb)};
    variant = {nix_string(variants)};
    options = {nix_string(options)};
  }};
  console.keyMap = pkgs.runCommand "install-console-keymap" {{ }} ''
    ${{pkgs.buildPackages.ckbcomp}}/bin/ckbcomp -I${{pkgs.xkeyboard_config}}/share/X11/xkb \\
      -layout {shlex.quote(primary)}{console_variant} > "$out"
  '';

  users.users.{quoted["username"]} = {{
    isNormalUser = true;
    description = {quoted["fullname"]};
    extraGroups = [ "wheel" "networkmanager" "video" "render" ]
      ++ lib.optional config.virtualisation.libvirtd.enable "libvirtd"
      ++ lib.optional config.programs.wireshark.enable "wireshark"
      ++ lib.optional config.virtualisation.docker.enable "docker";
    hashedPasswordFile = "/var/lib/nixos-secrets/user-password.hash";
  }};

{home_manager}{guest_integration}{ssh_access}{monitoring}  # Compatibility baseline, not the current release version.
  system.stateVersion = "26.05";
  my-os-setup.nas.mountUser = {quoted["username"]};
}}
'''



class Installer:
    def __init__(self, host, progress, debug, translate, copy_prefix=(), phase=lambda name, fraction: None):
        self.host = host
        self.progress = progress
        self.phase = phase
        self.debug = debug
        self.translate = translate
        self.copy_prefix = copy_prefix


    def write_file(self, path, contents, mode="0644"):
        self.host("install", "-m", mode, "/dev/null", path)
        # tee echoes its input; never expose configuration or password hashes.
        self.host("tee", path, input=contents, capture=True)


    def deploy_system(self, root, config, installation, spice, selected_ssh, get_password, context,
                      *, prepare_only=False, system=None):
        source = Path(config["source"])
        if not (source / "flake.lock").is_file():
            raise ValueError(self.translate("Pinned configuration is missing from the image."))
        destination = root / "etc/nixos"
        context["phase"] = self.translate("Preparing target configuration")
        self.host("mkdir", "-p", destination)
        self.host("cp", "-r", str(source) + "/.", destination)
        self.host("chmod", "-R", "u+rwX,go+rX,go-w", destination)
        if not prepare_only:
            self.provision_repository(source, destination, config["repositoryRemote"])
        self.write_file(destination / "installation.json", json.dumps(installation, indent=2) + "\n")
        context["phase"] = self.translate("Generating hardware configuration")
        # Refresh aliases after partitioning/formatting; settle alone only waits
        # for queued events and does not refresh stale UUID properties (#62444).
        self.host("udevadm", "trigger", "--action=change", "--subsystem-match=block")
        self.host("udevadm", "settle")
        hardware = self.host(HARDWARE_GENERATOR, "--root", root, "--show-hardware-config", capture=True).stdout
        self.write_file(destination / "hardware-configuration.nix", hardware)
        if spice and not Path("/dev/virtio-ports/com.redhat.spice.0").exists():
            raise ValueError(self.translate("The SPICE guest channel is missing."))
        ssh = "ssh" in selected_ssh
        remote_unlock = "initramfs" in selected_ssh
        unlock_wifi = False
        if remote_unlock:
            context["phase"] = self.translate("Preparing early-boot SSH access")
            self.host(REMOTE_UNLOCK_HARDWARE, "--output",
                 destination / "remote-unlock-hardware.nix")
            unlock_wifi = self.host(REMOTE_UNLOCK_PROVISION, "--root", root,
                               capture=True).stdout.strip() == "wifi"
        self.write_file(destination / "configuration.nix", local_configuration(
            installation, spice=spice, ssh=ssh, remote_unlock=remote_unlock, unlock_wifi=unlock_wifi,
            amd_monitoring=has_amdgpu()))
        if prepare_only:
            return
        context["phase"] = self.translate("Preparing user access")
        secrets = root / "var/lib/nixos-secrets"
        self.host("install", "-d", "-m", "0700", secrets)
        password = get_password()
        hashed = subprocess.run(
            ["mkpasswd", "--method=yescrypt", "--stdin"], input=password + "\n",
            text=True, check=True, stdout=subprocess.PIPE,
        ).stdout
        self.write_file(secrets / "user-password.hash", hashed, "0600")
        # No passwords/passphrases are copied into the flake or the Nix Store.
        del password, hashed
        self.progress(0.1)
        install_command = [
            "nixos-install", "--root", root, "--no-root-passwd",
            *(["--system", system] if system else [
                "--flake", f"path:{destination}#{installation['hostname']}",
                "--no-write-lock-file", "--no-update-lock-file",
            ]), "--no-channel-copy",
            "--option", "build-dir", "/nix/var/nix/builds",
            # Nixpkgs' perl-5.42.3-env for activation sets allowSubstitutes = false.
            # Override that only for installation, never in the target's nix.settings.
            "--option", "substitute", "true",
            "--option", "always-allow-substitutes", "true",
        ]
        if system:
            install_command.extend(["--option", "substitute", "false"])
        # Keep nixos-install's live-store substituter and configured online caches.
        # Offline completeness is verified by network-isolated tests, not by
        # disabling package sources during ordinary installation.
        context["phase"] = self.translate("System installation")
        self.phase("prepare", 1)
        self.phase("install", 0)
        self.host(*install_command, stream=True)
        self.phase("install", 1)
        self.phase("finalize", 0)
        if installation["variant"] != "base":
            # Initialize once; subsequent KDE changes must survive rebuilds.
            zone = Path(installation["timezone"])
            if zone.is_absolute() or ".." in zone.parts:
                raise ValueError(self.translate("Invalid installation timezone."))
            context["phase"] = self.translate("Setting target time zone")
            self.host("nixos-enter", "--root", root, "-c",
                      f"test -f {shlex.quote(f'/etc/zoneinfo/{zone}')}")
            self.host("ln", "-sfn", f"/etc/zoneinfo/{zone}", root / "etc/localtime")
        # Resolve the installed profile inside the target, never the live system.
        # A fresh installation deliberately replaces any previous installation root.
        context["phase"] = self.translate("Preserving initial system generation")
        self.preserve_installation(root)
        self.phase("finalize", 1)
        self.progress(1.0)


    def preserve_installation(self, root):
        """Keep the installed system closure alive independently of profile cleanup."""
        self.host("nixos-enter", "--root", root, "-c",
             'set -eu; system=$(readlink -e /nix/var/nix/profiles/system); '
             'case "$system" in /nix/store/*) ;; *) exit 1 ;; esac; '
             'nix-store --add-root /nix/var/nix/gcroots/nixos-install --realise "$system"; '
             '"$system/sw/bin/manage-uki-entries" "$system"')


    def provision_repository(self, source, destination, remote):
        """Clone the ISO's Git folder locally; never fetch from the network."""
        repository = source / "repository"
        if not (repository / ".git/HEAD").is_file():
            raise ValueError(self.translate("Git repository is missing from the image."))
        git = ["git", "-c", f"safe.directory={repository}"]
        branch = self.host(*git, "-C", repository, "symbolic-ref", "--short", "HEAD", capture=True).stdout.strip()
        revision = self.host(*git, "-C", repository, "rev-parse", "HEAD", capture=True).stdout.strip()
        checkout = destination / "my-os-setup"
        if not (checkout / ".git/HEAD").is_file():
            self.host(*git, "clone", "--no-local", "--branch", branch, repository, checkout)
        if self.host("git", "-C", checkout, "rev-parse", "HEAD", capture=True).stdout.strip() != revision:
            raise ValueError(self.translate("Git repository revision does not match the image."))
        self.host("git", "-C", checkout, "remote", "set-url", "origin", remote)
        self.host("git", "-C", checkout, "branch", "--set-upstream-to",
             f"origin/{branch}", branch)
        self.host("git", "-C", checkout, "-c", "user.name=NixOS installer",
             "-c", "user.email=nixos-installer@localhost", "-c", "tag.gpgSign=false",
             "tag", "--force", "--annotate", "nixos-install", "--message",
             "Initial repository revision deployed by the NixOS installer", revision)
        # The source link is only installation transport, not host configuration.
        self.host("rm", destination / "repository")


    def copy_file(self, source, target, completed, total, report=None):
        # Reset an existing file so its old size cannot inflate retry progress.
        self.host("install", "-m", "0644", "/dev/null", target)
        command = list(self.copy_prefix) + ["cp", "--reflink=never", "-L", str(source), str(target)]
        with subprocess.Popen(command) as process:
            while True:
                try:
                    code = process.wait(timeout=0.25)
                except subprocess.TimeoutExpired:
                    copied = min(target.stat().st_size, source.stat().st_size)
                    self.progress(min(0.99, (completed + copied) / total))
                    if report is not None:
                        report(completed + copied)
                    continue
                if code:
                    raise subprocess.CalledProcessError(code, command)
                break
        if report is not None:
            report(completed + source.stat().st_size)


    def copy_offline_maps(self, root, files, context):
        context["phase"] = self.translate("Copying offline maps")
        destination = root / OFFLINE_MAPS_DIRECTORY
        total = sum(size for _, size in files)
        check_offline_map_space(destination, total)
        self.host("install", "-d", "-m", "0755", destination)
        completed = 0
        for source, size in files:
            with tempfile.TemporaryDirectory(prefix=".copy-", dir=destination) as staging:
                target = Path(staging) / source.name
                self.copy_file(source, target, completed, total)
                target.replace(destination / source.name)
            completed += size
            self.progress(completed / total)


    def model_copy_reporter(self, total):
        last_time = time.monotonic()
        last_bytes = 0

        def report(copied):
            nonlocal last_time, last_bytes
            now = time.monotonic()
            elapsed = now - last_time
            if elapsed < 3:
                return
            rate = max(0, copied - last_bytes) / elapsed / 1024**2
            self.debug(self.translate("Model copy: {copied:.2f} / {total:.2f} GiB ({rate:.1f} MiB/s)").format(
                rate=rate, copied=copied / 1024**3, total=total / 1024**3))
            last_time, last_bytes = now, copied

        return report


    def copy_model_weights(self, root, config, context, directories=None):
        models = Path(config["models"])
        if not models.is_dir():
            raise ValueError(self.translate("Model weights are missing from the image."))
        context["phase"] = self.translate("Copying model weights")
        models_directory = Path(config["modelsDirectory"])
        if not models_directory.is_absolute() or ".." in models_directory.parts or models_directory == Path("/"):
            raise ValueError(self.translate("Invalid model directory."))
        target_models = root / models_directory.relative_to("/")
        # The image uses symlinked Store files/directories; enumerate their contents.
        sources = [models] if directories is None else [models / directory for directory in directories]
        files = sorted(Path(folder) / name for source in sources
                       for folder, dirs, names in os.walk(source, followlinks=True)
                       for name in names)
        total = sum(path.stat().st_size for path in files)
        if not files or total == 0:
            raise ValueError(self.translate("Model weights are missing from the image."))
        self.debug(self.translate("Copying {count} model files: {bytes} bytes ({gib:.2f} GiB) to {target}").format(
            count=len(files), bytes=total, gib=total / 1024**3, target=str(models_directory)))
        self.progress(0.0)
        self.host("mkdir", "-p", target_models)
        completed = 0
        report = self.model_copy_reporter(total)
        for source in files:
            relative = source.relative_to(models)
            target = target_models / relative
            size = source.stat().st_size
            self.debug(self.translate("Copying {name}: {bytes} bytes ({gib:.2f} GiB) to {target}").format(
                name=str(relative), bytes=size, gib=size / 1024**3,
                target=str(models_directory / relative)))
            self.host("mkdir", "-p", target.parent)
            self.copy_file(source, target, completed, total, report)
            completed += size
            self.progress(min(0.99, completed / total))
        self.host("chmod", "-R", "u+rwX,go+rX,go-w", target_models)
        self.host("nixos-enter", "--root", root, "-c",
             "chown -R gufo:gufo /var/lib/gufo " + shlex.quote(str(models_directory)))
        self.progress(1.0)
        self.debug(self.translate("Model copying completed: {bytes} bytes in {count} files.").format(
            bytes=total, count=len(files)))



def validate_target(host, root, remote_unlock):
    if root == Path("/") or (root / "boot").resolve() != root / "boot":
        raise InstallerInputError("Use a separate target root, with /boot mounted directly below it.")
    try:
        host("mountpoint", "-q", root)
    except subprocess.CalledProcessError:
        raise InstallerInputError("Mount the target root filesystem at --root before installing.") from None
    try:
        boot_fs = host("findmnt", "--noheadings", "--output", "FSTYPE",
                       "--mountpoint", root / "boot", capture=True).stdout.strip()
    except subprocess.CalledProcessError:
        raise InstallerInputError("Mount the EFI partition at /boot under the target root.") from None
    if boot_fs != "vfat":
        raise InstallerInputError("The target /boot must be a mounted VFAT filesystem.")
    if remote_unlock:
        try:
            # Btrfs subvolumes can have a virtual mount device number (0:N).
            # Use the mounted block source without the subvolume suffix.
            device = host("findmnt", "--noheadings", "--nofsroot", "--output", "SOURCE",
                          "--mountpoint", root, capture=True).stdout.strip()
            types = (host("lsblk", "--inverse", "--noheadings", "--raw", "--output", "TYPE",
                          "--", device, capture=True).stdout.splitlines()
                     if device.startswith("/dev/") else [])
        except subprocess.CalledProcessError:
            types = []
        if not types:
            raise InstallerInputError('Cannot verify root encryption. Check the mounts or remove "initramfs" from "ssh".')
        if "crypt" not in types:
            raise InstallerInputError('Initramfs SSH requires an encrypted target root. Remove "initramfs" from "ssh" to install without it.')


OFFLINE_MAPS_DIRECTORY = Path("var/lib/offline-maps")


class OfflineMapSpaceError(Exception):
    pass


def check_offline_map_space(destination, required):
    # The target directory may not exist until activation. Check its filesystem.
    while True:
        try:
            stats = os.statvfs(destination)
            break
        except FileNotFoundError:
            if destination == destination.parent:
                raise
            destination = destination.parent
    available = stats.f_bavail * stats.f_frsize
    if required > available:
        raise OfflineMapSpaceError(
            f"Not enough space for offline maps: {required / 1024**3:.1f} GiB required, "
            f"{available / 1024**3:.1f} GiB available. Free up space or deselect offline maps."
        )


def offline_map_files(plan, config):
    selected = plan.get("copyOfflineMaps", False)
    if type(selected) is not bool:
        raise InstallerInputError('"copyOfflineMaps" must be true or false.')
    if not selected:
        return []
    if not config.get("offlineMaps"):
        raise InstallerInputError("This ISO does not include offline maps.")
    directory = Path(config["offlineMaps"])
    try:
        manifest = json.loads((directory / "manifest.json").read_text())
        if not isinstance(manifest, dict) or not manifest:
            raise ValueError
        files = []
        for name, size in sorted(manifest.items()):
            if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._+-]*\.(?:obf|tif|sqlitedb|extra)", name):
                raise ValueError
            path = directory / name
            if type(size) is not int or size <= 0 or not path.is_file() or path.stat().st_size != size:
                raise ValueError
            files.append((path, size))
        return files
    except (OSError, ValueError):
        raise InstallerInputError("The ISO's offline map bundle is incomplete or invalid.") from None


def cli():
    import argparse

    def host(*args, input=None, capture=False, stream=False, quiet=False):
        return subprocess.run(list(map(str, args)), input=input, text=True, check=True,
                              stdin=subprocess.DEVNULL if input is None else None,
                              stdout=subprocess.PIPE if capture else None,
                              stderr=subprocess.DEVNULL if quiet else None)

    installer = Installer(host, lambda value: None, lambda message: print(message, flush=True),
                          gettext.gettext)

    parser = argparse.ArgumentParser(description="Install into an already mounted NixOS target")
    parser.add_argument("--root", required=True, type=Path)
    parser.add_argument("--plan", required=True, type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--prepare-only", action="store_true",
                      help="Generate the target configuration for building on another host")
    mode.add_argument("--system", help="Install a prebuilt system already imported into the target store")
    parser.add_argument("--progress-events", action="store_true",
                        help="Emit structured progress records alongside command output")
    args = parser.parse_args()

    def event(**record):
        if args.progress_events:
            print("MY_OS_INSTALL_PROGRESS " + json.dumps(record), flush=True)

    installer.phase = lambda name, fraction: event(phase=name, fraction=fraction)
    installer.phase("prepare", 0)
    context = {"phase": "Validating installation inputs"}
    installed = False
    try:
        if os.geteuid() != 0:
            raise InstallerInputError("Run my-os-install as root, for example with sudo -n after arranging privileges.")
        if not args.root.is_absolute():
            raise InstallerInputError("--root must be an absolute path to the mounted target.")
        try:
            root = args.root.resolve(strict=True)
        except OSError:
            raise InstallerInputError("Cannot resolve --root. Check that the target is mounted and accessible.") from None
        try:
            text = args.plan.read_text(encoding="utf-8")
        except OSError:
            raise InstallerInputError("Cannot read --plan. Check the path and read permissions.") from None
        except UnicodeError:
            raise InstallerInputError("--plan must be encoded as UTF-8.") from None
        if args.plan.suffix.lower() not in {".yaml", ".yml"}:
            raise InstallerInputError("--plan requires a .yaml or .yml file.")
        import yaml

        try:
            plan = yaml.safe_load(text)
        except yaml.YAMLError:
            raise InstallerInputError("--plan must contain valid YAML. See the README for an example.") from None
        try:
            config = json.loads(Path(__file__).with_name("image.json").read_text())
        except (OSError, ValueError):
            raise InstallerInputError("Cannot load the bundled installer configuration. Use an intact live ISO.") from None
        fields = ("username", "fullname", "hostname", "timezone", "locale")
        if not isinstance(plan, dict):
            raise InstallerInputError("The installation plan must be a JSON object.")
        if type(plan.get("version")) is not int or plan["version"] != 1:
            raise InstallerInputError('Set the installation plan "version" to 1.')
        for key in fields:
            if not isinstance(plan.get(key), str):
                raise InstallerInputError(f'The required field "{key}" must be a string.')
        if not re.fullmatch(r"[a-z][a-z0-9_-]{0,30}", plan["username"]) or plan["username"] in {
            "root", "gufo", "nixos", "nobody", "daemon", "sshd",
        }:
            raise InstallerInputError('Choose a non-reserved "username": 1–31 lowercase letters, digits, underscores or hyphens, starting with a letter.')
        if not re.fullmatch(r"[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?", plan["hostname"]):
            raise InstallerInputError('Use a single "hostname" label with letters, digits or hyphens, starting and ending with a letter or digit.')
        zone = plan["timezone"]
        try:
            ZoneInfo(zone)
        except (ValueError, ZoneInfoNotFoundError):
            raise InstallerInputError('Use an IANA "timezone", such as "Europe/Berlin" or "UTC".') from None
        ssh = plan.get("ssh", [])
        guest_integration = plan.get("guestIntegration")
        if "spice" in plan:
            raise InstallerInputError('Replace "spice" with "guestIntegration": "spice" or null.')
        if guest_integration not in (None, "spice"):
            raise InstallerInputError('"guestIntegration" must be "spice" or null, or be omitted.')
        spice = guest_integration == "spice"
        if not isinstance(ssh, list) or any(choice not in ("ssh", "initramfs") for choice in ssh):
            raise InstallerInputError('"ssh" must be an array containing only "ssh" and/or "initramfs", or empty to disable both.')
        validate_target(installer.host, root, "initramfs" in ssh)
        for index, (layout, variant) in enumerate(keyboard_layouts(plan.get("keyboardLayouts")), 1):
            flags = ["-variant", variant] if variant else []
            try:
                installer.host("ckbcomp", "-layout", layout, *flags, capture=True, quiet=True)
            except subprocess.CalledProcessError:
                raise InstallerInputError(f'Entry {index} in "keyboardLayouts" could not be compiled. Check its layout and variant.') from None
        if spice and not Path("/dev/virtio-ports/com.redhat.spice.0").exists():
            raise InstallerInputError('"guestIntegration" is set to "spice", but no SPICE channel was found.')
        models = plan.get("copyAiModelWeights", False)
        if type(models) is not bool:
            raise InstallerInputError('"copyAiModelWeights" must be true or false.')
        directories = None
        if "aiModels" in plan:
            if "copyAiModelWeights" in plan:
                raise InstallerInputError('Use either "aiModels" or "copyAiModelWeights", not both.')
            selection = plan["aiModels"]
            catalog = config.get("modelCatalog", {})
            if not isinstance(selection, list) or any(type(item) is not str for item in selection):
                raise InstallerInputError('"aiModels" must be an array of model IDs.')
            if len(set(selection)) != len(selection):
                raise InstallerInputError('"aiModels" must not contain duplicate model IDs.')
            for item in selection:
                if item not in catalog or not (Path(config["models"]) / catalog[item]).is_dir():
                    raise InstallerInputError(f'Model {item!r} is not available on this ISO.')
            directories = [catalog[item] for item in selection]
            models = bool(directories)
        if models and (not config.get("models") or not Path(config["models"]).is_dir()):
            raise InstallerInputError('This ISO has no model weights. Use an ISO with weights or set "copyAiModelWeights" to false.')
        maps = offline_map_files(plan, config)
        installation = {key: plan[key] for key in (*fields, "keyboardLayouts")} | {"variant": config["target"]}
        if args.prepare_only:
            installer.deploy_system(root, config, installation, spice, set(ssh), None, context,
                                    prepare_only=True)
            return 0
        if maps:
            check_offline_map_space(root / OFFLINE_MAPS_DIRECTORY, sum(size for _, size in maps))
        if args.system and (not re.fullmatch(r"/nix/store/[0-9a-z]{32}-[a-zA-Z0-9+._?=-]+", args.system)
                            or not (root / args.system.lstrip("/") / "bin/switch-to-configuration").is_file()):
            raise InstallerInputError("Import the prebuilt NixOS system into the target store first.")
        if sys.stdin.isatty():
            raise InstallerInputError("Supply the password on stdin from a protected file, not from a terminal.")
        try:
            password = sys.stdin.read(1024).removesuffix("\n")
        except (OSError, UnicodeError):
            raise InstallerInputError("Cannot read the password from stdin. Check the protected input file.") from None
        if not password:
            raise InstallerInputError("No password received on stdin. Redirect a protected password file into the installer.")
        if not 8 <= len(password) <= 128 or any(char in password for char in "\n\r\0"):
            raise InstallerInputError("The password on stdin must be one line of 8–128 characters, without NUL or carriage returns.")
        installer.deploy_system(root, config, installation, spice, set(ssh), lambda: password, context,
                                system=args.system)
        installed = True
        carry_live_wifi(host, root, installer.debug)
        if models:
            installer.phase("models", 0)
            installer.progress = lambda fraction: event(phase="models", fraction=fraction)
            installer.copy_model_weights(root, config, context, directories)
        if maps:
            context["mapsStarted"] = True
            installer.phase("maps", 0)
            installer.progress = lambda fraction: event(phase="maps", fraction=fraction)
            installer.copy_offline_maps(root, maps, context)
        return 0
    except InstallerInputError as error:
        print(f"Installation failed: {error}", file=sys.stderr)
        return 1
    except OfflineMapSpaceError as error:
        detail = str(error)
    except subprocess.CalledProcessError as error:
        detail = f"A required command failed (exit status {error.returncode}). Review the preceding output."
    except OSError as error:
        detail = f"An operating system operation failed (errno {error.errno}). Check the target and live media."
    except (ValueError, KeyError, TypeError, AttributeError):
        detail = "Unexpected installer data. Check the installation plan and use an intact live ISO."
    print(f"Installation failed during {context['phase']}: {detail}", file=sys.stderr)
    if context.get("mapsStarted"):
        print("NixOS was installed; offline map copying is incomplete. Do not reformat to retry.", file=sys.stderr)
        return 21
    if installed:
        print("NixOS was installed; model copying is incomplete. Do not reformat to retry.", file=sys.stderr)
    return 20 if installed else 1



if __name__ == "__main__":
    sys.exit(cli())
