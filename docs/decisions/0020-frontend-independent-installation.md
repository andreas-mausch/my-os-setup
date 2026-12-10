---
status: accepted
date: 2026-12-10
deciders: []
supersedes: []
superseded-by: []
---

# 0020: Frontend-independent NixOS installation and provisioning

## Context

[ADR-0001](0001-installation-interface.md) covers the choice of Calamares and
records Disko as replaced. The current Calamares workflow runs system deployment
and model copying as separate jobs. The new goal is one installation command
usable by Calamares, a future TUI and operators with an already mounted target.
The command must also be able to run fully unattended once the caller has
prepared the target and supplied the required inputs.
The primary workflow starts by booting the target from the project's USB live
image. The operator can install through Calamares, a future local TUI, or a
plain CLI over SSH into that live session. The SSH path is required and must
not depend on either frontend or on an operating system already installed on
the target. PXE boot and deployment to existing remote systems (e.g. VPSs) are
outside the current scope.

## Decision

Keep partitioning, mounting and unmounting with the caller. Extract the existing
deployment logic into a standalone CLI that validates the mounted target, writes
native NixOS configuration, invokes unmodified `nixos-install`, preserves the
initial generation and completes requested model copying and Wi-Fi profile
transfer before reporting success. Keep progress and phase-specific errors;
distinguish a failed data transfer from a failed system installation.

The unattended path must not require a TTY or prompt for confirmation,
privilege escalation or credentials. The caller provides privileges and
secrets up front. Missing required inputs or an invalid target result in a
nonzero exit rather than a prompt; validate them before writing to the target.
Calamares and a future TUI are optional frontends. Either can collect inputs
interactively before invoking the CLI, but neither is required for installation.
An SSH operator or automation can prepare and mount the target separately,
then invoke the same CLI on the remote host without a graphical session,
Calamares runtime or Polkit prompt.

Use a small versioned plan for the request and standard representations where
applicable (e.g. OpenSSH `authorized_keys`). Keep passwords and WLAN credentials
out of the plan, arguments, logs and Nix Store. Do not export Calamares Global
Storage wholesale. Set console and graphical keyboard layouts explicitly.

## Options considered

| Option                      | Verdict      | Why                                                             |
| --------------------------- | ------------ | --------------------------------------------------------------- |
| Keep Calamares jobs         | Insufficient | Lowest immediate effort, but no Calamares-free SSH path         |
| Document native commands    | Insufficient | Unattended installation, but no single call for the whole flow  |
| Shared CLI                  | Recommended  | Reuses native `nixos-install` and existing project logic        |
| `nixos-anywhere`            | Not selected | Client-driven SSH workflow for inputs already on the target      |
| Patch `nixos-install`       | Not selected | Adds upstream patch maintenance without removing local logic     |
| NixOS activation scripts    | Not selected | Also run on boot and system switches                            |
| First boot (e.g. cloud-init) | Not selected | Cannot finish provisioning before reboot                        |
| Disko / `disko-install`     | Optional     | Can prepare the target before the shared CLI runs               |
| `nixos-wizard`              | Not selected | Reviewed TUI did not install the selected source flake         |

[`nixos-wizard` was reviewed in ADR-0001](0001-installation-interface.md#candidate-investigation-nixos-wizard).
Upstream HEAD was rechecked on 2026-12-10 and still matched the reviewed
commit `386def227ec27ea61bdfd9c3e7afeab7da39102a`. The Source Flake field
stores the selection in `_flake_path`, but the installer writes its generated
`configuration.nix` and runs `nixos-install --root /mnt` without `--flake`.
It therefore installs the generated configuration rather than the selected
project flake. This finding applies to the checked revision.
Reconsider it as an optional TUI frontend if it can delegate to the shared CLI;
the unattended SSH path must not depend on it.

`nixos-install --no-root-passwd` can install a prepared configuration unattended,
but does not coordinate model copying, live Wi-Fi profile transfer or preservation
of the initial generation. Keeping those steps in Calamares would require a
separate orchestration path over SSH. The reviewed upstream installer exposes
no general pre/post-install callback.

`nixos-anywhere --phases install` can skip disk provisioning and reboot, but
stages extra files from the SSH client. ISO models and live Wi-Fi profiles are
already on the target; SSH is a way to access it, not an installer dependency.

The previous Disko implementation used `--extra-files`
  for configuration, secrets and models, but still needed an interactive
  wrapper for disk selection, safeguards and confirmation (`d5b0d4a`).
  `a2b994c` replaced that stack with native Calamares jobs. The inspected
  history does not establish a separate decisive objection to Disko.
  Upstream still documents declarative disk provisioning, a non-destructive
  mount mode and offline installation. Mount mode is not the same as handing
  over an already mounted target without Disko managing its layout. Disko is
  worth reconsidering as an optional provisioning backend for unattended
  installs, not as a dependency of the shared post-mount CLI.

## Consequences

- The CLI owns the install-plan contract, validation, progress and partial
  failure reporting. It must not format or unmount the target.

## Validation

- [x] Unattended CLI installation over SSH without a TTY or Calamares, using a
  mounted encrypted target and no model weights. The system booted from disk
  without the ISO; OS SSH and graphical login worked. Initramfs SSH unlock
  was verified after enabling it in a separate generation.
- [x] Calamares installation without model weights on Desktop ISO `4277257`.
  Calamares invoked `my-os-install` with a YAML plan, which invoked native
  `nixos-install`. Disk boot without the ISO, initramfs SSH unlock, OS SSH,
  graphical login and SPICE worked.
- [x] Keyboard layout setup accepted as working by the tester. The recorded
  Calamares run used US only; it did not exercise multi-layout switching or
  distinguish layouts at the local LUKS prompt.

Model-weight copying and live Wi-Fi reconnection were not part of these runs.

## References

- [ADR-0008: Installer extension boundaries](0008-installer-extension-boundaries.md).
- [Disko upstream documentation](https://github.com/nix-community/disko/blob/master/docs/disko-install.md).
- [nixos-anywhere reference](https://nix-community.github.io/nixos-anywhere/reference.html).
- [NixOS installer source, 25.11](https://github.com/NixOS/nixpkgs/blob/nixos-25.11/pkgs/by-name/ni/nixos-install/nixos-install.sh).
