---
status: open
status-description: "Client and server settings prepared; end-to-end verification on bosgamem5 pending"
---

# Helix falls back to 16 colors over SSH on bosgamem5

## Symptoms and diagnosis

In a Konsole SSH session on `bosgamem5`, Helix fell back to a 16-color
theme instead of the configured [`rasmus`](../../modules/helix/config.toml)
theme. `TERM` was `xterm-256color`. Starting Helix with an explicit
True Color hint restored the expected colors:

```bash
env COLORTERM=truecolor hx /etc/nixos/configuration.nix
```

The Manjaro client already had `COLORTERM=truecolor`, but `ssh -G bosgamem5`
showed no `SendEnv` rule for it. OpenSSH transfers `TERM` automatically when
allocating a pseudo-terminal. `COLORTERM` is separate: the client must send
it and the server must accept it. Other hosts can also work without it if
Helix detects RGB support through the server's terminfo entry.

## Fix and verification

The Manjaro client's `~/.ssh/config` now uses `SendEnv COLORTERM` under
`Host *`. This sends the local value only when it is set. The shared
[NixOS SSH module](../../modules/ssh/default.nix) likewise configures
all-host client forwarding and `AcceptEnv COLORTERM` on enabled servers.
This leaves `TERM` and Helix's True Color detection unchanged.

`ssh -G` confirmed the client setting for `bosgamem5` and a second host.
Nix evaluation confirmed both settings in the Desktop profile. The module
change has not yet been activated on `bosgamem5`.

After deploying the updated module and running `sudo nixos-rebuild switch`
on `bosgamem5`, open a fresh connection from Konsole:

```bash
ssh bosgamem5 'printenv COLORTERM'
ssh -t bosgamem5 'hx /etc/nixos/configuration.nix'
```

Expect `truecolor` from the first command and the `rasmus` theme without an
environment override in the second. Move this issue to `solved/` once both
checks pass.
