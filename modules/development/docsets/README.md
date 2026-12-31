# Offline documentation in Zeal

Home Manager links the packaged Rust and Python 3 docsets into Zeal's default
storage on the installed system. The offline ISO includes them for installation.
If a manually installed `Rust.docset` or `Python.docset` already exists there,
move it out of the docsets directory before activating the Nix-managed version.

`flake.nix` tracks Zeal's `latest` URLs, while `flake.lock` pins the currently
selected versioned archive URLs and their hashes under `locked`. To select a
newer documentation release, run `nix flake update docsets/rust` or
`nix flake update docsets/python` from the repository root, then set the updated
input's `locked.url` to the new versioned Zeal URL. Already built offline ISOs
are unaffected.

To add another docset, declare a `flake = false` archive input in
[`flake.nix`](flake.nix). Archives must contain one top-level `.docset` directory.
The installed directory is named after the input with its first letter
capitalized; the archive's directory name need not match.
