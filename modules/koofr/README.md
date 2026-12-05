# Manual Koofr mount

Desktop profiles provide the Manjaro `koofr:` remote at `/mnt/koofr` through
rclone's native mount helper. No boot mount or automatic upload job is added.
The mountpoint is created automatically, owned by the installation's primary
user, with mode 0755 rather than world-write permissions.

```sh
mount /mnt/koofr
fusermount3 -u /mnt/koofr
```

Existing installations select the owner locally:

```nix
my-os-setup.koofr.mountUser = "YOUR_USER";
```

The selected user's home supplies `.config/rclone/rclone.conf`,
`.password-store` and `.cache/rclone`. Configure the `koofr` remote locally;
the encrypted rclone configuration is unlocked using `pass rclone/config`.
The password store and GPG key must be usable by that user. No configuration,
credentials, keys or cache contents are committed. Without a selected owner,
the mountpoint and paths default to root.

The original `vfs_cache_mode=writes` is retained: writes are buffered locally
and uploaded after closing. Wait for pending uploads before unmounting, and
do not remove the cache while uploads are outstanding. This is not an offline
sync or backup service. No `allow_other` is enabled.

KDE Solid recognizes rclone fstab mounts natively, so Dolphin should expose
the mount without an extra bookmark. Real Koofr authentication, mounting and
Dolphin interaction still require testing with the user's local secrets.
