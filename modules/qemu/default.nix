{ ... }:
{
  imports = [ ../home-manager ];
  home-manager.sharedModules = [ ./home.nix ];
  programs.virt-manager.enable = true;
  virtualisation.libvirtd.enable = true;
  virtualisation.libvirtd.nss = {
    enable = true;
    enableGuest = true;
  };
}
