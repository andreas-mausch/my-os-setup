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

Six extensions follow the pinned Nixpkgs input. Advanced New File and Hurl
Runner follow the `vscode-extensions` flake input's Open VSX release catalog,
filtered for compatibility with the installed VSCodium version. All versions
and download hashes update through `nix flake update`; none are manually
pinned in the module. VSCodium never updates itself or its extensions.
The development module supplies JDK 27 for local PlantUML rendering;
Graphviz is installed here. No separate JRE competes with the default JDK.

Hurl Runner (`jellydn.vscode-hurl-runner`) is additionally installed from
Open VSX through that catalog. It includes Hurl syntax highlighting
and runs the declared Hurl package through an absolute path, even when this
module is used without the general CLI tools module. In a `.hurl` file,
use `Hurl Runner: Run File` or `Ctrl+Alt+F` to execute the file.

The old Manjaro comment proposing `password-store = "basic"` is not applied:
it was not active configuration and would weaken credential storage.
No personal credentials, extension accounts or workspace files are included.

VM checks cover configuration deployment, installed extension discovery and
CLI startup. Interactive extension activation, project-specific ESLint/Vue
behavior and PlantUML rendering require separate testing.
