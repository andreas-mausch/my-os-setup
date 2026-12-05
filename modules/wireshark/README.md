# Wireshark

Base enables the native Wireshark module (CLI tools including tshark and
dumpcap) and installs termshark. Desktop profiles select the Qt GUI package.
The NixOS module supplies a capability wrapper for dumpcap restricted to the
`wireshark` group. GUI and terminal interfaces do not run as root. USB capture
is not enabled.

The installer-created primary user and reference user conditionally join
`wireshark`. Existing installations need an explicit local assignment:

```nix
users.users.YOUR_USER.extraGroups = [ "wireshark" ];
```

Re-login after adding the group. Membership permits capture of potentially
sensitive network traffic. No captures or personal preferences are committed.
