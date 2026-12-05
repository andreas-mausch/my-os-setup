{ ... }:
{
  # Nixpkgs Docker includes the Compose CLI plugin by default.
  virtualisation.docker = {
    enable = true;
    enableOnBoot = true;
  };
}
