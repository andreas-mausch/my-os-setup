{ ... }:
{
  # Uses nixpkgs' native programs.obs-studio module: installs the wrapped
  # OBS Studio package and supports plugins through programs.obs-studio.plugins.
  programs.obs-studio.enable = true;
}
