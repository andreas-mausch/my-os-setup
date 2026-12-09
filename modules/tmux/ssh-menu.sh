#!/usr/bin/env bash
set -euo pipefail

file="$HOME/.config/tmux/servers.yaml"
if [[ ! -f "$file" ]]; then
    tmux unbind-key S
    exit 0
fi

fail() {
    tmux display-message "SSH menu: $1"
    exit 1
}

# Validate the structure before converting to tab-separated records.
yq -e 'tag == "!!seq"' "$file" >/dev/null || fail "Expected a server list"
yq -e '[.[] | select(tag != "!!map" or length != 3 or
  (.user | tag) != "!!str" or (.host | tag) != "!!str" or
  (.key | tag) != "!!str")] | length == 0' "$file" >/dev/null \
    || fail "Each server needs exactly user, host and key strings"
rows=$(yq -r '.[] | [.user, .host, .key] | @tsv' "$file") \
    || fail "Invalid servers.yaml"

[[ -n "$rows" ]] || fail "Server list is empty"

# Quote arguments for tmux's command parser, not a shell.
quote() {
    local value=$1
    value=${value//\\/\\\\}
    value=${value//\"/\\\"}
    printf '"%s"' "$value"
}

declare -A keys=()
menu=(bind-key -N 'SSH server menu' S display-menu -T 'SSH servers')
while IFS=$'\t' read -r user host key; do
    [[ "$user" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*$ ]] || fail "Invalid user"
    [[ "$host" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*$ ]] || fail "Invalid host"
    [[ "$key" =~ ^[A-Za-z0-9]$ ]] || fail "Keys must be single letters or digits"
    [[ ! -v "keys[$key]" ]] || fail "Duplicate menu key: $key"
    keys[$key]=1

    destination="$user@$host"
    exists="#{m:*1*,#{W:#{?#{==:#{window_name},$destination},1,0}}}"
    select="select-window -t $(quote "#{session_id}:=$destination")"
    create="new-window -t $(quote '#{session_id}:') -n $(quote "$destination") $(quote "ssh -t -- $destination")"
    command="if-shell -F $(quote "$exists") $(quote "$select") $(quote "$create")"
    menu+=("$destination" "$key" "$command")
done <<< "$rows"

# Install only after the entire list passed validation.
tmux "${menu[@]}"
