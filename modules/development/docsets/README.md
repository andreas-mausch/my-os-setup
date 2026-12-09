# Offline documentation in Zeal

Home Manager links the packaged Rust and Python 3 docsets into Zeal's default
storage on the installed system. The offline ISO includes them for installation.
If a manually installed `Rust.docset` or `Python.docset` already exists there,
move it out of the docsets directory before activating the Nix-managed version.

`nix flake update` refreshes the docsets from Zeal's `latest` URLs.
If a fresh build cannot fetch the archive matching `flake.lock` because
`latest` has moved, run `nix flake update docsets/rust` or
`nix flake update docsets/python` from the repository root and retry.
Already built offline ISOs are unaffected.

To add another docset, declare a `flake = false` archive input in
[`flake.nix`](flake.nix). Archives must contain one top-level `.docset` directory.
The installed directory is named after the input with its first letter
capitalized; the archive's directory name need not match.
