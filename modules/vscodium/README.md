# VSCodium

Desktop-derived profiles install VSCodium, the selected free Code–OSS variant.
Home Manager manages its default profile and seven extensions from Manjaro:
EditorConfig, ESLint, GitLens, Vue, Stylelint, Advanced New File and PlantUML.
Thunder Client is intentionally excluded at the user's request; hurl is
already installed by the CLI tools module.

Personal settings remain in `settings.json`. The obsolete
`workbench.activityBar.visible = false` is expressed using the current
`workbench.activityBar.location = "hidden"` setting. Browser/editor-managed
updates are disabled; extensions and settings are declarative. Existing
configuration conflicts receive Home Manager backups.

Six extensions follow the pinned Nixpkgs input. Advanced New File is fetched
from Open VSX at build time with an explicit version and hash in
`extensions.nix`; its pin must be updated separately from `nix flake update`.
Java and Graphviz are installed for local PlantUML rendering.

The old Manjaro comment proposing `password-store = "basic"` is not applied:
it was not active configuration and would weaken credential storage.
No personal credentials, extension accounts or workspace files are included.

VM checks cover configuration deployment, installed extension discovery and
CLI startup. Interactive extension activation, project-specific ESLint/Vue
behavior and PlantUML rendering require separate testing.
