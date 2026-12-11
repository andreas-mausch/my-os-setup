{ pkgs, git-activity, ... }:
{
  imports = [ ../home-manager ];
  programs.git.enable = true;
  programs.git.config.include.path = "${./config}";
  # The installed setup repository is root-owned but also inspected by users.
  programs.git.config.safe.directory = "/etc/nixos/my-os-setup";
  environment.systemPackages = with pkgs; [
    lazygit
    tig
    bat
    delta
    git-filter-repo
    (import ./activity.nix { inherit pkgs git-activity; })
  ];
  home-manager.sharedModules = [ ./home.nix ];
  programs.fish.shellAliases.lg = "lazygit";
  programs.fish.interactiveShellInit = builtins.readFile ./git-bundle-remote.fish;
}
