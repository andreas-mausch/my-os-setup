# NixOS Cheatsheet

## Update the system and software

```bash
sudo nix flake update --flake path:/etc/nixos
sudo nixos-rebuild switch
```

## Install software permanently

Find a package: [search.nixos.org/packages](https://search.nixos.org/packages).

```bash
sudo nano /etc/nixos/configuration.nix
```

Extend the package list (add `pkgs` to the module arguments if needed):

```nix
environment.systemPackages = with pkgs; [ jq ];
```

```bash
sudo nixos-rebuild switch
```

## Try software temporarily

```bash
nix run nixpkgs#jq -- --version
nix shell nixpkgs#jq
```

Leave the temporary shell with `exit`.
