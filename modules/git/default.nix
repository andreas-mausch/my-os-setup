{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  programs.git.enable = true;
  programs.git.config.include.path = "${./config}";
  environment.systemPackages = with pkgs; [
    lazygit
    tig
    bat
    delta
    git-filter-repo
    (import ./activity.nix { inherit pkgs; })
  ];
  home-manager.sharedModules = [ ./home.nix ];
  programs.fish.shellAliases.lg = "lazygit";
  programs.fish.interactiveShellInit = builtins.readFile ./git-bundle-remote.fish;
}
