{ pkgs }:
pkgs.runCommand "pass-tests"
  {
    nativeBuildInputs = [
      pkgs.pass
      pkgs.gnupg
    ];
  }
  ''
    export HOME="$TMPDIR/home"
    export GNUPGHOME="$HOME/.gnupg"
    export PASSWORD_STORE_DIR="$HOME/.password-store"
    mkdir -p "$GNUPGHOME"
    chmod 700 "$GNUPGHOME"
    # Disposable test keys are generated at build time, never committed.
    trap 'gpgconf --kill all' EXIT
    gpg --batch --pinentry-mode loopback --passphrase "" \
      --quick-generate-key 'Test <test@example.invalid>' default default never
    pass init test@example.invalid
    printf '%s\n' test-rclone-password | pass insert --echo rclone/config
    test -f "$PASSWORD_STORE_DIR/rclone/config.gpg"
    test "$(pass rclone/config)" = test-rclone-password
    touch "$out"
  ''
