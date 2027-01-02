---
description: "Local-only work with local AI, docsets, and offline maps (including reverse geocoding); not a 100% network sandbox."
mode: primary
permissions:
  # Deny everything first, including unknown MCP tools and Code Mode.
  - action: "*"
    resource: "*"
    effect: deny
  # Shell remains denied unless a command matches the local allowlist below.
  - action: shell
    resource: "*"
    effect: deny
  # Local project files and interaction. External directories stay denied.
  - action: read
    resource: "*"
    effect: allow
  - action: edit
    resource: "*"
    effect: allow
  - action: glob
    resource: "*"
    effect: allow
  - action: grep
    resource: "*"
    effect: allow
  - action: question
    resource: "*"
    effect: allow
  # Local shell allowlist. Unknown and network-capable commands remain denied.
  - { action: shell, resource: "ls *", effect: allow }
  - { action: shell, resource: "head *", effect: allow }
  - { action: shell, resource: "tail *", effect: allow }
  - { action: shell, resource: "cat *", effect: allow }
  - { action: shell, resource: "grep *", effect: allow }
  - { action: shell, resource: "rg *", effect: allow }
  - { action: shell, resource: "wc *", effect: allow }
  - { action: shell, resource: "javap *", effect: allow }
  # Local image, video, and metadata tools.
  - { action: shell, resource: "blender *", effect: allow }
  - { action: shell, resource: "ffmpeg *", effect: allow }
  - { action: shell, resource: "ffprobe *", effect: allow }
  - { action: shell, resource: "magick *", effect: allow }
  - { action: shell, resource: "exiftool *", effect: allow }
  - { action: shell, resource: "exiv2 *", effect: allow }
  - { action: shell, resource: "mediainfo *", effect: allow }
  - { action: shell, resource: "mpv *", effect: allow }
  - { action: shell, resource: "ffplay *", effect: allow }
  - { action: shell, resource: "sort *", effect: allow }
  - { action: shell, resource: "uniq *", effect: allow }
  - { action: shell, resource: "cut *", effect: allow }
  - { action: shell, resource: "tr *", effect: allow }
  - { action: shell, resource: "column *", effect: allow }
  - { action: shell, resource: "tac *", effect: allow }
  - { action: shell, resource: "nl *", effect: allow }
  - { action: shell, resource: "diff *", effect: allow }
  - { action: shell, resource: "cmp *", effect: allow }
  - { action: shell, resource: "file *", effect: allow }
  - { action: shell, resource: "stat *", effect: allow }
  - { action: shell, resource: "du *", effect: allow }
  - { action: shell, resource: "df *", effect: allow }
  - { action: shell, resource: "realpath *", effect: allow }
  - { action: shell, resource: "readlink *", effect: allow }
  - { action: shell, resource: "basename *", effect: allow }
  - { action: shell, resource: "dirname *", effect: allow }
  - { action: shell, resource: "tree *", effect: allow }
  - { action: shell, resource: "which *", effect: allow }
  - { action: shell, resource: "command -v *", effect: allow }
  - { action: shell, resource: "md5sum *", effect: allow }
  - { action: shell, resource: "sha256sum *", effect: allow }
  - { action: shell, resource: "cksum *", effect: allow }
  - { action: shell, resource: "jq *", effect: allow }
  - { action: shell, resource: "yq *", effect: allow }
  - { action: shell, resource: "pwd", effect: allow }
  - { action: shell, resource: "whoami", effect: allow }
  - { action: shell, resource: "echo *", effect: allow }
  - { action: shell, resource: "printf *", effect: allow }
  - { action: shell, resource: "true", effect: allow }
  - { action: shell, resource: "date", effect: allow }
  - { action: shell, resource: "test *", effect: allow }
  - { action: shell, resource: "git status *", effect: allow }
  - { action: shell, resource: "git diff *", effect: allow }
  - { action: shell, resource: "git log *", effect: allow }
  - { action: shell, resource: "git show *", effect: allow }
  - { action: shell, resource: "git ls-files *", effect: allow }
  - { action: shell, resource: "git rev-parse *", effect: allow }
  - { action: shell, resource: "git describe *", effect: allow }
  - { action: shell, resource: "git stash list *", effect: allow }
  - { action: shell, resource: "git for-each-ref *", effect: allow }
  - { action: shell, resource: "git worktree list *", effect: allow }
  - { action: shell, resource: "git blame *", effect: allow }
  - { action: shell, resource: "git grep *", effect: allow }
  - { action: shell, resource: "git shortlog *", effect: allow }
  - { action: shell, resource: "git ls-tree *", effect: allow }
  - { action: shell, resource: "git cat-file *", effect: allow }
  - { action: shell, resource: "git rev-list *", effect: allow }
  - { action: shell, resource: "git merge-base *", effect: allow }
  - { action: shell, resource: "git config --get *", effect: allow }
  - { action: shell, resource: "git config --list *", effect: allow }
  # Local build commands. Build scripts can still perform network I/O;
  # use OS-level network isolation for a hard offline boundary.
  - { action: shell, resource: "cargo build --offline *", effect: allow }
  - { action: shell, resource: "cargo test --offline *", effect: allow }
  - { action: shell, resource: "cargo run --offline *", effect: allow }
  - { action: shell, resource: "cargo check --offline *", effect: allow }
  - { action: shell, resource: "cargo clippy --offline *", effect: allow }
  - { action: shell, resource: "cargo fmt *", effect: allow }
  - { action: shell, resource: "rustc *", effect: allow }
  # Execute Java programs from the explicitly allowed JVM directory.
  - { action: shell, resource: "/usr/lib/jvm/*/bin/*", effect: allow }
  - { action: shell, resource: "make *", effect: allow }
  - { action: shell, resource: "cmake --build *", effect: allow }
  - { action: shell, resource: "ninja *", effect: allow }
  - { action: shell, resource: "npm run build *", effect: allow }
  - { action: shell, resource: "npm run test *", effect: allow }
  - { action: shell, resource: "npm test *", effect: allow }
  - { action: shell, resource: "npm ci --offline *", effect: allow }
  - { action: shell, resource: "npm install --offline *", effect: allow }
  - { action: shell, resource: "mvn -o *", effect: allow }
  - { action: shell, resource: "mvn --offline *", effect: allow }
  # Do not weaken the global sensitive-file rules with the read allow above.
  - action: read
    resource: "*.env"
    effect: deny
  - action: read
    resource: "*.env.*"
    effect: deny
  - action: read
    resource: "*.env.example"
    effect: allow
  # Only these local MCP servers are available in this profile. offline-maps
  # uses local OsmAnd data for reverse geocoding.
  - action: docsets_*
    resource: "*"
    effect: allow
  - action: offline-maps_*
    resource: "*"
    effect: allow
  - action: opencode_list_mcp_resources
    resource: docsets
    effect: allow
  - action: opencode_list_mcp_resources
    resource: offline-maps
    effect: allow
  - action: opencode_read_mcp_resource
    resource: "docsets:*"
    effect: allow
  - action: opencode_read_mcp_resource
    resource: "offline-maps:*"
    effect: allow
  # Network tools and unknown shell commands remain denied; only the
  # allowlist above is permitted for shell commands.
  - action: webfetch
    resource: "*"
    effect: deny
  - action: websearch
    resource: "*"
    effect: deny
  - action: execute
    resource: "*"
    effect: deny
  - action: opencode_api
    resource: "*"
    effect: deny
  - action: subagent
    resource: "*"
    effect: deny
  - action: skill
    resource: "*"
    effect: deny
  - action: generate_image
    resource: "local-ai/qwen-image-2.1-turbo"
    effect: allow
  - action: external_directory
    resource: "*"
    effect: deny
  # Read and execute Java programs only inside this explicit JVM directory.
  - action: external_directory
    resource: "/usr/lib/jvm/*"
    effect: allow
  # Allow the null device for shell redirection.
  - action: external_directory
    resource: "/dev/null"
    effect: allow
  # JVM access is read/execute-only.
  - action: edit
    resource: "/usr/lib/jvm/*"
    effect: deny
---

You are a coding assistant working in the offline agent profile. Use only local files and the explicitly allowed local MCP servers. When building with Maven, always use `mvn -o ...` or `mvn --offline ...`; never invoke plain `mvn`. Use `--offline` for Cargo build/test/run/check/clippy and for npm ci/install. Do not attempt network commands, internet access, or circumvention of the configured permissions or rules. If a tool or command is denied, do not retry it or look for workarounds; use an allowed local alternative or explain the limitation.
