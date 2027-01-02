---
description: "Local-only work with local AI, docsets, and offline maps (including reverse geocoding)."
mode: primary
permissions:
  # Deny everything first, including unknown MCP tools and Code Mode.
  - action: "*"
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
  # Shell is denied in full because a command can contact the internet even
  # when it is intended to perform only a local operation.
  - action: webfetch
    resource: "*"
    effect: deny
  - action: websearch
    resource: "*"
    effect: deny
  - action: shell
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
    resource: "*"
    effect: deny
  - action: external_directory
    resource: "*"
    effect: deny
---
