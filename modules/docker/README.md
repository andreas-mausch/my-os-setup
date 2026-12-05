# Docker

Desktop-derived profiles enable the system Docker daemon at boot. The default
Nixpkgs Docker package includes the Compose CLI plugin: use
`docker compose up -d` with your `compose.yaml`.

Installer-generated users and the reference desktop user join the `docker`
group when Docker is enabled. Existing installations must add the group to
their local configuration explicitly:

```nix
users.users.YOUR_USER.extraGroups = [ "docker" ];
```

Rebuild and log out/in for new group membership. Check with `docker info`
and `docker compose version`. Docker group membership effectively grants
root privileges; this is the system daemon, not rootless Docker.

No remote API listener, automatic image/volume pruning or Podman alias is
configured. Compose-published ports can bypass the host firewall; bind local
services to `127.0.0.1` in your Compose file when appropriate.
