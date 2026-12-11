#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "Usage: $0 PROFILE SSH_TARGET ROOT_UUID REPOSITORY_DIR < password-file"
  echo 'Profiles: base, desktop, gaming, ai, full.'
  echo 'The target must have /mnt and /mnt/boot mounted and a plan at /var/tmp/desktop-plan.yaml.'
}

if [[ $# == 1 && $1 == --help ]]; then
  usage
  exit 0
fi
if [[ $# != 4 || -t 0 ]]; then
  usage >&2
  exit 2
fi

profile=$1
case "$profile" in
  base|desktop|gaming|ai|full) ;;
  *) usage >&2; exit 2 ;;
esac
target=$2
uuid=$3
exec 3<&0 </dev/null
repository=$(realpath -- "$4")
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

[[ $uuid =~ ^[[:xdigit:]]{8}(-[[:xdigit:]]{4}){3}-[[:xdigit:]]{12}$ ]] || {
  echo 'Supply the UUID of the mounted Btrfs filesystem.' >&2
  exit 2
}
test -f "$repository/.git/HEAD"
test -f local/ssh-keys/authorized_keys

ssh_target=(ssh -T -o BatchMode=yes -o StrictHostKeyChecking=yes -- "$target")
guard="test \"\$(findmnt -n -o UUID --mountpoint /mnt)\" = '$uuid';
test \"\$(findmnt -n -o FSTYPE --mountpoint /mnt)\" = btrfs;
test \"\$(findmnt -n -o FSTYPE --mountpoint /mnt/boot)\" = vfat"
remote() {
  local command="$guard; $1"
  "${ssh_target[@]}" "sudo -n sh -ec '${command//\'/\'\\\'\'}'"
}

remote 'test -d /sys/firmware/efi; test -f /var/tmp/desktop-plan.yaml; findmnt -R /mnt' </dev/null

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
installer=$(nix build --print-out-paths --out-link "$work/installer" ".#installer-cli-$profile" \
  --override-input repository "path:$repository" \
  --override-input ssh-keys "path:$PWD/local/ssh-keys" --no-write-lock-file)
nix_pkg=$(nix build --print-out-paths --out-link "$work/nix" ".#nixosConfigurations.$profile.pkgs.nix^out")

remote 'mkdir -p /mnt/nix /nix' </dev/null
nix-store -qR "$installer" "$nix_pkg" > "$work/bootstrap-paths"
tar -C / -cf - -T "$work/bootstrap-paths" | remote 'tar --skip-old-files -C /mnt -xf -'

in_store() {
  remote "unshare --mount sh -ec \"mount --bind /mnt/nix /nix;
    export PATH=$nix_pkg/bin:\\\$PATH;
    exec $*\""
}

mapfile -t bootstrap < "$work/bootstrap-paths"
nix-store --dump-db "${bootstrap[@]}" |
  in_store "$nix_pkg/bin/nix-store --store local?root=/mnt --load-db"

install_command="$installer/bin/my-os-install --root /mnt --plan /var/tmp/desktop-plan.yaml"
in_store "$install_command --prepare-only" </dev/null
mkdir "$work/config"
remote 'tar -C /mnt/etc/nixos --exclude=./my-os-setup -cf - .' </dev/null |
  tar -C "$work/config" -xf -
hostname=$(jq -er .hostname "$work/config/installation.json")
[[ $hostname =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$ ]]
system=$(nix build --print-out-paths --out-link "$work/system" --no-write-lock-file \
  "path:$work/config#nixosConfigurations.$hostname.config.system.build.toplevel")

nix-store -qR "$system" > "$work/system-paths"
mapfile -t closure < "$work/system-paths"
nix-store --export "${closure[@]}" |
  in_store "$nix_pkg/bin/nix-store --store local?root=/mnt --import >/dev/null"
in_store "$install_command --system $system" <&3
echo 'Installation complete. Reboot from the target disk when ready.'
