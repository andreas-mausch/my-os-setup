# NixOS Cheatsheet

## Update the system and software

```bash
sudo nix flake update --flake path:/etc/nixos
sudo nixos-rebuild switch
```

## Find a package

Search [search.nixos.org/packages](https://search.nixos.org/packages).

## Try software temporarily

```bash
nix run nixpkgs#jq -- --version
nix shell nixpkgs#jq
```

Leave the temporary shell with `exit`.

## Install software for your user

Install a package persistently in your user profile without changing the NixOS configuration:

```bash
nix profile install nixpkgs#jq
```

## Install software system-wide

For packages that should be part of the reproducible system setup, use `environment.systemPackages`.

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
