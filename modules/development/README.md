# Development toolchains

Desktop-derived profiles install Rust, Cargo, rustfmt, Clippy and a native C compiler/linker,
Node.js with npm, JDK 27, Python 3.15, and Maven using the same JDK.
OpenCode is installed from Nixpkgs (V2); configuration and provider credentials
remain user-managed. Its version follows the locked Nixpkgs input.
Rust Analyzer is already provided by the Helix module; `RUST_SRC_PATH` supplies
the matching Rust standard-library sources. Additional utilities include `bc`
for shell calculations, `dfu-util` for USB DFU firmware flashing, and `plumber`
for message-system CLIs. `vagrant` is omitted because the pinned Nixpkgs
package is unfree (`bsl11`).

No rustup, nvm or other toolchain version manager is needed. Versions are
locked through the flake. Node follows Nixpkgs' latest stable alias; Java and
Python explicitly select their current stable major versions rather than
the older default aliases or prereleases. New major versions may require
updating these selections; patch updates follow `nix flake update`.

No pip package is added to the system interpreter. Use Nix development shells
and `python.withPackages` for project dependencies. Python's built-in `venv`
remains available; create an environment without bootstrapping pip with
`python3 -m venv --without-pip .venv`.

Project-specific Nix development shells can select other toolchain versions.
Language servers with their own JDK/Python dependencies are not overridden.

See [Offline documentation in Zeal](docsets/README.md) for docset setup and updates.
