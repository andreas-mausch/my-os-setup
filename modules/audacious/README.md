# Audacious

Desktop profiles install Audacious. Home Manager deploys the unchanged Manjaro
configuration and Winamp Classic skin, appending the user's XDG skin path as
the original installation script did. Existing files receive Home Manager
backups; managed configuration is read-only. Playlists remain application data.

The skin applies to the Winamp-style interface (select it in Audacious); this
migration does not add a new default-interface preference absent from the old
configuration. No global hotkey plugin or MIME default is enabled. PipeWire
and WirePlumber are already configured by NixOS, not replaced by Manjaro packages.
