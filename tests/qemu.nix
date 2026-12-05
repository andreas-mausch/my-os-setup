{ pkgs }:
pkgs.testers.runNixOSTest {
  name = "qemu-libvirt";
  nodes.machine = {
    imports = [ ../modules/qemu ];
    users.users.test = {
      isNormalUser = true;
      extraGroups = [ "libvirtd" ];
    };
    virtualisation.memorySize = 2048;
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("libvirtd.service")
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
  '';
}
