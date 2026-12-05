{ pkgs, ... }:
{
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
  environment.etc."xdg/user-tmpfiles.d/git-tools.conf".text = ''
    d %h/.config/lazygit :0755 - - -
    C %h/.config/lazygit/config.yml :0644 - - - ${./lazygit.config.yml}
    d %h/.config/bat :0755 - - -
    C %h/.config/bat/config :0644 - - - ${./bat.config}
    d %h/.config/tig :0755 - - -
    C %h/.config/tig/config :0644 - - - ${./tig.config}
  '';
  programs.fish.shellAliases.lg = "lazygit";
  programs.fish.interactiveShellInit = builtins.readFile ./git-bundle-remote.fish;
}
