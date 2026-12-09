# tmux

Run `mux` to attach to the `work` session or create it.
The default prefix is `Ctrl+b`. Press `Prefix + ?` to view key bindings.

## SSH menu

Create `~/.config/tmux/servers.yaml` with your servers:

```yaml
- user: andreas
  host: example-server
  key: e
- user: admin
  host: another-server
  key: b
```

Use a unique single letter or digit for each `key`.
Press `Prefix + r` to reload, then `Prefix + S` to open the menu.
Selecting a server opens SSH or switches to its existing window.

The file is optional and stays private. Copy it separately to new systems.
Do not include passwords or private keys. IPv6 literals are not supported.
