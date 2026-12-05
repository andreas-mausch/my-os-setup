{ pkgs }:
pkgs.testers.runNixOSTest {
  name = "wireshark-capture";
  nodes.machine = {
    imports = [
      ../modules/wireshark
      ../modules/wireshark/desktop.nix
    ];
    users.users.test = {
      isNormalUser = true;
      extraGroups = [ "wireshark" ];
    };
    users.users.other.isNormalUser = true;
    environment.systemPackages = [ pkgs.xvfb-run ];
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("multi-user.target")
    machine.succeed("runuser -u test -- xvfb-run wireshark --version")
    machine.succeed("runuser -u test -- termshark --version")
    machine.succeed("runuser -u test -- dumpcap -D | grep lo")
    machine.fail("runuser -u other -- /run/wrappers/bin/dumpcap -D")
    machine.succeed("install -d -o test -g users /tmp/capture")
    machine.succeed("runuser -u test -- sh -c 'dumpcap -i lo -f icmp -a duration:5 -w /tmp/capture/test.pcapng > /tmp/capture/log 2>&1 & echo $! > /tmp/capture/pid'")
    machine.wait_until_succeeds("grep 'Capturing on' /tmp/capture/log")
    machine.succeed("ping -c 3 127.0.0.1")
    machine.wait_until_succeeds("grep 'Packets captured:' /tmp/capture/log")
    packets = machine.succeed("runuser -u test -- tshark -r /tmp/capture/test.pcapng -Y icmp -T fields -e ip.src")
    assert "127.0.0.1" in packets, packets
  '';
}
