# yt-dlp

Base-derived profiles install yt-dlp from Nixpkgs. Updates run through
`nix flake update` and a system rebuild, not yt-dlp's self-updater.
Home Manager deploys the unchanged Manjaro configuration to
`~/.config/yt-dlp/config`, backing up existing conflicting files.

The configuration names downloads using date, title and ID, prefers MP4,
720p and 30 fps, and embeds thumbnails, metadata, chapters and subtitles.
These are format preferences, not strict limits. Embedding subtitles does
not itself request downloading all available subtitles.

The Nixpkgs package supplies its media-processing dependencies. No cookies,
accounts or download archives are included. Actual site downloads and
embedding behavior require separate testing.
