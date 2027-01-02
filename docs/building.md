# Building and reusing the configuration

[Project overview and installation](../README.md). Release tags, changelog
maintenance and ISO `version.txt` contents are described in
[releases and versioning](releases.md).

## Requirements and checks

Use Linux x86_64 with a working Nix installation/store and `nix-command`/`flakes` enabled. If necessary, prefix commands
with `nix --extra-experimental-features 'nix-command flakes' …`; the Flake cannot enable features for its invoking Nix.

Use the committed lock for existing releases. Run `nix flake lock` when initially creating a lock; archive it with the
configuration. Do not update dependencies just to repeat a build.

```bash
nix fmt
nix build .#checks.x86_64-linux.installer-tests
nix build --max-jobs 1 .#checks.x86_64-linux.profile-desktop-tests
nix build --max-jobs 1 .#checks.x86_64-linux.reusable-desktop-tests
```

See [check tiers and memory](checks.md) for focused versus full-suite execution,
the split profile/module matrix and the observed evaluator OOM failures.

Focused tests do not prove a complete installation or boot.
When verifying offline installation, boot a finished ISO in a UEFI VM **without a network adapter**, choose identity and
language different from the reference, then test installation, LUKS unlock, login and the selected applications after
removing the ISO. This describes the evidence needed for an offline claim, not additional mandatory regression builds.
See [validation policy](decisions/0010-validation-and-evidence.md) and
[recorded limitations](issues/solved/2026-11-25_offline-installation.md).

Installation ISOs need the build revision as a separate Git folder, including `.git`.
Commit intended changes and build from a named branch. Create a clean, independent local clone:

```bash
repository_dir=$(mktemp -d /tmp/opencode/iso-repository.XXXXXX)
git clone --no-hardlinks --single-branch --branch "$(git branch --show-current)" . "$repository_dir"
nix build .#iso-desktop --out-link result-desktop \
  --override-input repository "path:$repository_dir" --no-write-lock-file
```

After the build, the temporary clone can be removed. No project lock is changed. Always create the clone from the
same clean commit being built; the clone does not include uncommitted changes. Unpushed commits are supported; the initial
offline source is the exact build revision. Commit intended changes first and keep unrelated untracked files outside
the checkout. Direct ISO outputs reject the default build-only placeholder input. Focused checks do not need a Git folder.
The folder includes history: never commit secrets, including in earlier revisions. Do not supply a personal checkout
with credential-bearing Git configuration, hooks or unrelated files; use the fresh clone above.

## Build-supplied SSH access keys

The live installer runs SSH on TCP port 22 only when public keys are supplied.
Empty files and comment-only files leave the service disabled. Password, keyboard-interactive
and root login are disabled. Supply public keys explicitly through the `ssh-keys`
Flake input; no personal keys are read from the build host automatically.

Create `local/ssh-keys/authorized_keys` in this checkout, with one public SSH key
per line. The `/local/` directory is Git-ignored and is not committed. For two
existing public SSH keys:

```bash
mkdir -p local/ssh-keys
cat ~/.ssh/key1.pub ~/.ssh/key2.pub > local/ssh-keys/authorized_keys
nix build .#iso-desktop --out-link result-desktop \
  --override-input repository "path:$repository_dir" \
  --override-input ssh-keys "path:$PWD/local/ssh-keys" \
  --no-write-lock-file
```

Use the same override for other ISO variants. Never place private keys in that
directory: the input and public-key file become part of the ISO/Nix Store.
For an OpenPGP authentication key, export its public SSH key with
`gpg --export-ssh-key <KEY-ID>` and add it as a line in `authorized_keys`.
The explicit `path:` input includes the keys despite the Git ignore rule.
The default input contains no keys; live SSH remains disabled.
Rebuilding without the override does not retain previously supplied
keys. Keep the public-key input directory to reproduce personalized images.

Connect to live media as `nixos`: `ssh nixos@<guest-ip>`. In Calamares, opt in to
**SSH Access** to enable SSH on the installed system. The supplied keys authorize
the newly created user, not root. Without that selection, target SSH remains
disabled. The installed key file is retained under `/etc/nixos/ssh-authorized-keys`
and can be edited explicitly before a rebuild.

Initial SSH access in live media also grants the live user's existing sudo
privileges. Only authorize trusted keys. Server host keys are generated at boot,
not shared across images. Find the address with `ip -br addr` locally; host-side
libvirt DHCP lease discovery is another option.

## ISO with offline maps

The Full ISO includes the `offline-maps` package, using the OsmAnd archive
URLs and hashes in [the map manifest](../build/offline-maps/maps.lock.json).
Build `iso-full` using the same `repository` and, if applicable, `ssh-keys`
inputs as above. No additional input or ISO build script is needed.

```bash
nix build .#iso-full --out-link result-full \
  --override-input repository "path:$repository_dir" --no-write-lock-file
```

Nix reuses the maps if they are still in the store and only downloads missing
archives; it does not check for newer versions. If OsmAnd replaces an archive
before it can be fetched, the hash check fails. Keep a build result or a
separate `nix build .#offline-maps --out-link result-offline-maps` to protect
the unpacked snapshot from garbage collection. Other ISO profiles and the
standalone SSH installer do not pull maps. Check redistribution terms before
sharing a Full ISO.

On a map-enabled ISO, Calamares offers **Offline Maps → Copy bundled maps**
(off by default). For `my-os-install`, set `copyOfflineMaps: true` in the YAML
plan. The installer copies all bundled maps to `/var/lib/offline-maps` without
downloading anything. Allow enough space for the selected snapshot on the
build host and the target, in addition to the system and any model weights.
Calamares shows the additional space required for maps. The installer checks
free space on the mounted target before installing and again before copying
maps, because installation and model weights may consume that space.

To refresh maps for future ISOs, select archive-name prefixes from the
[OsmAnd catalog](https://osmand.net/get_indexes) with `--region` (repeatable).
By default this downloads standard and available Wikipedia archives, seeds the
local store, and writes a new manifest for review:

```bash
python3 scripts/pin-offline-maps.py local/maps-next.json --region Germany
```

Use repeatable `--type` options for additional regional types and
`--srtm-unit meters` or `--srtm-unit feet` to select a contour variant. Exact
world, terrain, depth and travel packages can instead be selected with
repeatable `--file ARCHIVE` options (catalog archive names, including `.zip`
where present), without `--region`. The checked-in manifest uses this explicit
selection for its world, terrain, nautical and Wikivoyage additions.

Replace `build/offline-maps/maps.lock.json` with the reviewed manifest when
you want to switch the ISO to that snapshot. `nix flake update` does not
refresh the map manifest or the maps on an installed system.

## Outputs

Names below are for `x86_64-linux`; `<profile>` is `base`, `desktop`, `gaming`, `ai` or `full`.

| Flake output                                      | Meaning                                             |
| ------------------------------------------------- | --------------------------------------------------- |
| `packages.x86_64-linux.iso-<profile>`               | Selected profile's live/install ISO                 |
| `packages.x86_64-linux.iso`, `default`              | Full ISO aliases                                    |
| `nixosConfigurations.<profile>`                   | Target system, not the live desktop                 |
| `nixosConfigurations.installer-<profile>`          | Live environment                                    |
| `nixosConfigurations.installer`                   | Full live alias                                     |
| `packages.x86_64-linux.offline-system`              | Full reference system with LUKS initrd components    |
| `packages.x86_64-linux.offline-source`              | Full archived setup and selected local input sources |
| `packages.x86_64-linux.models`                     | Full pinned model payload                           |
| `packages.x86_64-linux.calamares-extensions`        | Packaged installer extensions                       |
| `packages.x86_64-linux.calamares-welcome`           | Compiled early UEFI welcome extension                |

Installed systems additionally expose their configured hostname as a target for ordinary `nixos-rebuild switch`.
Artifacts appear through `result/`, not inside `build/`. Check actual image size before choosing/writing a USB drive.
AI/Full weights alone need roughly 115 GB; store/build requirements exceed image size. SquashFS uses Zstd level 3.

## SquashFS compression benchmark

Desktop payload benchmark, 2026-12-06, repository revision `9d33485`,
Nixpkgs revision `c555305170f8bdcc9d420912c04cdf3d6d61d08c`.
These are **SquashFS payload sizes**, not finished ISO sizes. Boot files and
ISO filesystem overhead are additional. The benchmark revision disables
compression; the project now selects Zstd level 3 in `build/live.nix` for
frequent test builds. The pinned NixOS default is Zstd level 19. These Desktop
measurements do not establish compression costs or savings for AI/Full models.

| Compression | Build time  | SquashFS size |
| ----------- | ----------- | ------------- |
| None        | 1 min 30 s  | 24.73 GiB     |
| Zstd 3      | 1 min 20 s  | 9.76 GiB      |
| Zstd 5      | 1 min 21 s  | 9.54 GiB      |
| Zstd 9      | 2 min 6 s   | 9.33 GiB      |
| Zstd 19     | 22 min 10 s | 8.78 GiB      |

Second round, same payload revision `9d33485`, sequential order 3, 5, 6, 7.
Distinct derivation names force new builds rather than reusing round-one
outputs. Levels 3 and 5 produce the same byte sizes as in the first round.

| Compression | Build time | SquashFS size |
| ----------- | ---------- | ------------- |
| Zstd 3      | 1 min 10 s | 9.76 GiB      |
| Zstd 5      | 1 min 25 s | 9.54 GiB      |
| Zstd 6      | 1 min 39 s | 9.40 GiB      |
| Zstd 7      | 1 min 55 s | 9.37 GiB      |

Each run uses the pinned NixOS `nixos/lib/make-squashfs.nix` builder and the
same `nixosConfigurations.installer-desktop.config.isoImage.storeContents`
as the previously built Desktop ISO, including its offline repository input.
Settings: four build cores, 1 MiB blocks, and the builder's standard metadata
and deduplication settings. Compression is `zstd -Xcompression-level LEVEL`,
or `null` for the uncompressed reference.

Times are wall-clock durations of `nix build`, including evaluation and
preparation, not isolated compressor CPU times. Runs are sequential, with one
measurement per setting and no deliberate cache warm-up. The first compressed
run also builds `closure-info`; later runs may benefit from filesystem caches.
Treat timings as indicative, not statistically controlled comparisons.
No boot, installation or decompression performance is measured here.

## Gufo binary cache

Gufo follows its default branch through `github:gufo-org/gufo`; `flake.lock` fixes the exact build revision.
`nix flake update gufo` advances it without updating unrelated top-level inputs; this does not select stable releases.
Its toolchain inputs deliberately do not follow host Nixpkgs, preserving upstream
package/cache compatibility. The Gufo cache supplements the NixOS cache; without it, large local builds may be needed.
Cache use means trusting builds signed by its key, not proof that those builds are correct or every output is available.

On a NixOS build host, import the shared definition into a host system module, adjusting the checkout path:

```nix
{
  nix.settings = import /path/to/repository/modules/generative-ai/cache.nix;
}
```

Activate it with `sudo nixos-rebuild switch`. On other distributions, generate entries from the same definition:

```bash
nix eval --json --file modules/generative-ai/cache.nix \
  | jq -r 'to_entries[] | "\(.key) = \(.value | join(" "))"'
```

Merge them with existing `/etc/nix/nix.conf` entries. The definition adds the cache/key without replacing Nix defaults;
blanket `trusted-users` access and automatic Flake configuration approval are unnecessary. AI/Full target and live
systems configure the daemon cache themselves; the development and generated target Flakes have no root `nixConfig`.

**Never restart the daemon during a running ISO build.** After all Nix builds finish, on a non-NixOS daemon host:

```bash
sudo systemctl restart nix-daemon.service
nix build .#offline-system --dry-run
```

Inspect whether Gufo/ROCm outputs are scheduled for substitution. A configured cache can still lack locked outputs.

## Module reuse and build internals

Import `profiles/*.nix` or `modules/generative-ai/` by file path; no `nixosModules` registry is exported. Provide
your own users and filesystems; AI also requires the `gufoPackage` module argument. The independent AI module can run
headless. Base/Desktop/Gaming policy is in the profiles, not extra feature wrappers. Repository-only host/reference
selection is isolated in `modules/target-configuration.nix`.

`build/iso.nix` composes the image, `live.nix` configures the live environment, `offline.nix` prepares reference outputs
and assembly tools, and `offline-source.nix` archives inputs. Non-AI archives omit Gufo and its toolchain inputs.
Each ISO contains its own target package set, not necessarily the Full `offline-system` output.

The live desktop comes from Nixpkgs' `installation-cd-graphical-calamares-plasma6.nix`, importing
`installation-cd-graphical-calamares.nix`. Native KDE, Polkit, views and partition/mount jobs remain upstream.
A variant-independent Calamares package gets a separate configuration wrapper; settings changes do not recompile it.
The Python adapter handles preflight, local settings, hardware generation, password-hash setup, NixOS installation and
model copying. Native user jobs are omitted because users are configured declaratively. The C++ welcome extension adds
UEFI requirements through the official ViewStep interface, without replacing the welcome page or patching Calamares.

Installed locks initially use local store paths; online URLs remain in the local Flake. Target `system.extraDependencies`
keeps sources available after ISO removal and garbage collection. The generated AI/Full Flake supplies the ISO's Gufo
revision only for its original retained source to preserve
package identity. Shared locales and prepared outputs allow dynamic identity/UUID assembly without bundling the full
kernel/ROCm source/compiler graph. Normal installation permits both local and configured remote sources; offline
tests must block networking separately. `--no-root-passwd` suppresses a prompt; root remains locked.

Design rationale and comparison evidence live in [ADRs](decisions/README.md), especially
[offline preparation](decisions/0003-offline-system-preparation.md) and
[source trust](decisions/0007-package-source-trust.md).
Reproducibility covers pinned configuration/packages/model selection, not bit-identical SSD contents: disk UUIDs and
LUKS/password salts are newly generated. Steam updates independently; long-term repeatability requires available
downloads or your own package/model archive.
