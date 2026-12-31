{ pkgs, home-manager, bip39keyPackage }:
let
  pamTest = pkgs.runCommand "pam-openpgp-test" { nativeBuildInputs = [ pkgs.stdenv.cc ]; } ''
    mkdir -p "$out/bin"
    cc -Wall -Wextra -Werror ${./pam-openpgp.c} -I${pkgs.pam}/include \
      -L${pkgs.pam}/lib -Wl,-rpath,${pkgs.pam}/lib -lpam -o "$out/bin/pam-openpgp-test"
  '';
in
pkgs.testers.runNixOSTest {
  name = "openpgp-pam-cache";
  node.specialArgs.homeManager = home-manager;
  node.specialArgs.bip39keyPackage = bip39keyPackage;
  nodes.machine = {
    imports = [ ../modules/openpgp/desktop.nix ];
    services.xserver.enable = true;
    services.displayManager.sddm.enable = true;
    services.desktopManager.plasma6.enable = true;
    users.users.test = {
      isNormalUser = true;
      initialPassword = "openpgp-test-only";
    };
    home-manager.users.test = { };
    environment.systemPackages = [ pamTest ];
    security.pam.services = {
      openpgp-auth.gnupg.enable = true;
    };
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    machine.succeed("grep -F 'personal-digest-preferences SHA256' /home/test/.gnupg/gpg.conf")
    machine.succeed("runuser -u test -- gpg --batch --with-colons --list-keys 6FB79D6D075A268571DE9E42C2C14B464D7B72E9 | grep -F 'fpr:::::::::6FB79D6D075A268571DE9E42C2C14B464D7B72E9'")
    machine.fail("runuser -u test -- gpg --batch --with-colons --list-secret-keys 6FB79D6D075A268571DE9E42C2C14B464D7B72E9")
    machine.succeed("grep -E '^allow-preset-passphrase *$' /etc/gnupg/gpg-agent.conf")
    machine.succeed("grep -E 'auth.*optional.*pam_gnupg.so.*store-only' /etc/pam.d/sddm")
    machine.succeed("grep -E 'session.*optional.*pam_gnupg.so' /etc/pam.d/sddm")
    machine.succeed("grep -E '^auth substack login' /etc/pam.d/sddm")
    machine.succeed("grep -E 'auth.*optional.*pam_gnupg.so' /etc/pam.d/kde")
    machine.succeed("printf '%s' openpgp-test-only | runuser -u test -- gpg --batch --pinentry-mode loopback --passphrase-fd 0 --quick-generate-key 'VM Test <test@example.invalid>' rsa1024 encr 0")
    machine.succeed("runuser -u test -- sh -c 'mkdir -p ~/.config; gpg --with-colons --with-keygrip --list-secret-keys | cut -d: -f10 | grep -E \"^[0-9A-F]{40}$\" > ~/.config/pam-gnupg'")
    machine.succeed("printf 'test message' | runuser -u test -- gpg --batch --trust-model always --recipient test@example.invalid --encrypt > /tmp/message.gpg")
    machine.succeed("runuser -u test -- gpg-connect-agent reloadagent /bye")
    machine.fail("runuser -u test -- gpg --batch --pinentry-mode error --decrypt /tmp/message.gpg")
    machine.fail("printf '%s\\n' wrong-password | pam-openpgp-test sddm session")
    machine.fail("runuser -u test -- gpg --batch --pinentry-mode error --decrypt /tmp/message.gpg")
    machine.succeed("printf '%s\\n' openpgp-test-only | pam-openpgp-test sddm session")
    machine.succeed("runuser -u test -- gpg --batch --pinentry-mode error --decrypt /tmp/message.gpg > /tmp/plaintext")
    assert machine.succeed("cat /tmp/plaintext") == "test message"
    machine.succeed("runuser -u test -- gpg-connect-agent reloadagent /bye")
    machine.fail("runuser -u test -- gpg --batch --pinentry-mode error --decrypt /tmp/message.gpg")
    machine.succeed("printf '%s\\n' openpgp-test-only | runuser -u test -- env XDG_RUNTIME_DIR=/run/user/1000 pam-openpgp-test openpgp-auth auth")
    machine.succeed("runuser -u test -- gpg --batch --pinentry-mode error --decrypt /tmp/message.gpg > /tmp/plaintext")
    assert machine.succeed("cat /tmp/plaintext") == "test message"
  '';
}
