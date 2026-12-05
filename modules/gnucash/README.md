# GnuCash

Desktop-derived profiles install GnuCash. Home Manager manages
`~/.local/share/gnucash/accelerator-map` and backs up conflicting files.

Only the six Manjaro deviations are stored in `accelerator-map.overrides`:
Ctrl+Alt+R for account reconciliation, Alt+J for jumping to a transaction,
Alt+L for double-line mode, and Alt+1/2/3 for register styles.

The deployed file is assembled at build time from the installed package's
`share/gnucash/ui/accelerator-map` followed by those overrides. Defaults
therefore follow Nixpkgs through `nix flake update` without a copied default
file in this repository. All other shortcuts retain upstream behavior.

No books, financial data or banking credentials are included. Interactive
shortcut behavior and banking integrations require separate testing.
