# Manual NAS mount

Desktop profiles declare the Manjaro NAS source `nas@nas:/mnt/nas` at
`/mnt/nas` using the native NixOS SSHFS filesystem module. It supplies the
mount helper and FUSE support. The mount is manual, not required at boot:
The mountpoint directory is created automatically by systemd-tmpfiles.

```sh
mount /mnt/nas
fusermount3 -u /mnt/nas
```

New installations assign the mountpoint to the installer-created primary user.
Existing installations must select the owner locally before mounting:

```nix
my-os-setup.nas.mountUser = "YOUR_USER";
```

The directory is not world-writable. Without a selected user it remains owned
by root; assigning `user` in fstab alone does not grant directory permissions.

The hostname `nas` must resolve. SSH authentication and host verification must
work for the mounting user; no private keys, passwords or known-host entries
are provisioned. There is no automatic reconnect, `allow_other`, boot mount or
Katalog indexing job. The GVfs visibility hint is retained from Manjaro, not
a guarantee that KDE will display a particular sidebar entry.

An existing directory at `/mnt/nas` is not proof that the NAS is mounted.
Check `findmnt -t fuse.sshfs --mountpoint /mnt/nas` before updating its catalog,
so a disconnected mount is not scanned as an empty local directory.
