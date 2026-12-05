{ pkgs }:
let
  helper = import ../modules/encryption/package.nix { inherit pkgs; };
in
pkgs.runCommand "encryption-helper-tests"
  {
    nativeBuildInputs = [
      pkgs.bash
      pkgs.gnugrep
      pkgs.python3
      pkgs.openssl
      pkgs.libargon2
      pkgs.xxd
      pkgs.coreutils
      pkgs.util-linux
      pkgs.systemd
      pkgs.gnused
      pkgs.cryptsetup
      pkgs.udisks
      pkgs.shellcheck
    ];
  }
  ''
    bash -n ${../modules/encryption/decrypt-and-mount.sh}
    shellcheck ${../modules/encryption/decrypt-and-mount.sh}
    runtime_path="$PATH"
    export PATH=/path-with-no-tools
    ${helper}/bin/decrypt-and-mount status opencode-test-unmapped > status.txt
    ${pkgs.gnugrep}/bin/grep -Fx 'Mapping: opencode-test-unmapped' status.txt
    ${pkgs.gnugrep}/bin/grep -Fx 'State: CLOSED' status.txt
    ${helper}/bin/decrypt-and-mount close opencode-test-unmapped > close.txt
    ${pkgs.gnugrep}/bin/grep -Fx 'Not open: opencode-test-unmapped' close.txt
    if ${helper}/bin/decrypt-and-mount open /not-a-block-device > invalid.txt; then
      exit 1
    fi
    ${pkgs.gnugrep}/bin/grep -F 'is not a block device' invalid.txt
    if ${helper}/bin/decrypt-and-mount > usage.txt; then
      exit 1
    fi
    ${pkgs.gnugrep}/bin/grep -Fx 'Usage:' usage.txt
    export PATH="$runtime_path"
    export PYTHONDONTWRITEBYTECODE=1
    python3 ${./test_encryption.py} ${../modules/encryption/decrypt-and-mount.sh}
    ${pkgs.coreutils}/bin/touch "$out"
  ''
