{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "qemu-libvirt";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [ ../modules/qemu ];
    users.users.test = {
      isNormalUser = true;
      extraGroups = [ "libvirtd" ];
    };
    home-manager.users.test = { };
    virtualisation.memorySize = 2048;
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("libvirtd.service")
    machine.wait_for_unit("home-manager-test.service")
    assert machine.succeed("runuser -u test -- virsh uri").strip() == "qemu:///system"
    machine.succeed("runuser -u test -- virsh list --all")
    machine.succeed("runuser -u test -- test ! -w /home/test/.config/libvirt/libvirt.conf")
    hosts = machine.succeed("grep '^hosts:' /etc/nsswitch.conf").split()
    assert "libvirt" in hosts and "libvirt_guest" in hosts, hosts
    assert hosts.index("libvirt") < hosts.index("dns"), hosts
    assert hosts.index("libvirt_guest") < hosts.index("dns"), hosts
    machine.succeed("test -e ${pkgs.libvirt}/lib/libnss_libvirt.so.2 && test -e ${pkgs.libvirt}/lib/libnss_libvirt_guest.so.2")
    machine.succeed("test -x /run/current-system/sw/bin/virt-manager")
    machine.succeed("runuser -u test -- virsh -c qemu:///system list --all")
    capabilities = machine.succeed("runuser -u test -- virsh -c qemu:///system domcapabilities --virttype qemu --arch x86_64")
    assert "<enum name='firmware'>" in capabilities
    assert "<value>efi</value>" in capabilities
    machine.succeed("runuser -u test -- virsh -c qemu:///system net-start default")
    machine.succeed("runuser -u test -- virsh -c qemu:///system net-info default | grep -E 'Active: +yes'")
    machine.succeed("cat > /tmp/test-vm.xml <<'EOF'\n<domain type='qemu'><name>migration-test</name><memory unit='MiB'>128</memory><vcpu>1</vcpu><os><type arch='x86_64'>hvm</type></os><devices><graphics type='vnc' autoport='yes' listen='127.0.0.1'/></devices></domain>\nEOF")
    machine.succeed("runuser -u test -- virsh -c qemu:///system define /tmp/test-vm.xml")
    machine.succeed("runuser -u test -- virsh -c qemu:///system start migration-test")
    assert machine.succeed("runuser -u test -- virsh -c qemu:///system domstate migration-test").strip() == "running"
    machine.succeed("runuser -u test -- virsh -c qemu:///system destroy migration-test")
    machine.succeed("runuser -u test -- virsh -c qemu:///system undefine migration-test")
    # Synthetic lease data tests NSS without downloading a guest OS.
    machine.succeed("printf '%s' '[{\"ip-address\":\"192.168.122.42\",\"mac-address\":\"52:54:00:11:22:33\",\"hostname\":\"nss-test-host\",\"expiry-time\":4102444800}]' > /var/lib/libvirt/dnsmasq/nss-test.status")
    machine.succeed("printf '%s' '[{\"domain\":\"nss-test-vm\",\"macs\":[\"52:54:00:11:22:33\"]}]' > /var/lib/libvirt/dnsmasq/nss-test.macs")
    for name in ["nss-test-host", "nss-test-vm"]:
        output = machine.succeed(f"runuser -u test -- getent ahostsv4 {name}")
        assert "192.168.122.42" in output, output
  '';
}
