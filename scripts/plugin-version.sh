#!/usr/bin/env bash
# Keep the plugin version in step across the manifests. Hosts such as Claude Code keep existing
# installs on a version until it changes, so every change to the skills or the MCP server configs
# needs a new one.
#
# Usage: scripts/plugin-version.sh bump          Bump the patch version in every manifest.
#        scripts/plugin-version.sh check <ref>   Fail if the manifests disagree, or if the skills
#                                                or MCP configs changed since <ref> without a
#                                                version bump.
set -euo pipefail
cd "$(dirname "$0")/.."

# Each file carries exactly one "version" key.
MANIFESTS=(plugin.json .cursor-plugin/plugin.json gemini-extension.json .claude-plugin/marketplace.json)
WATCHED=(skills .mcp.json mcp.json gemini-extension.json)

version_of() { # <file> [<ref>]
  local json
  if [[ -n "${2:-}" ]]; then json="$(git show "$2:$1" 2>/dev/null)" || return 0; else json="$(cat "$1")"; fi
  jq -r '.version // .plugins[0].version // empty' <<<"$json"
}

current="$(version_of "${MANIFESTS[0]}")"
for f in "${MANIFESTS[@]:1}"; do
  if [[ "$(version_of "$f")" != "$current" ]]; then
    echo "plugin-version: $f has version $(version_of "$f"), ${MANIFESTS[0]} has $current" >&2
    exit 1
  fi
done

case "${1:-}" in
  bump)
    next="${current%.*}.$((${current##*.} + 1))"
    sed -i.bak "s/\"version\": \"${current}\"/\"version\": \"${next}\"/" "${MANIFESTS[@]}"
    for f in "${MANIFESTS[@]}"; do rm "$f.bak"; done
    echo "plugin-version: $current -> $next"
    ;;
  check)
    base="${2:?usage: plugin-version.sh check <ref>}"
    if ! git rev-parse --verify --quiet "$base^{commit}" >/dev/null; then
      echo "plugin-version: unknown ref $base" >&2
      exit 1
    fi
    git diff --quiet "$base" -- "${WATCHED[@]}" && exit 0
    previous="$(version_of "${MANIFESTS[0]}" "$base")"
    if [[ "$current" == "$previous" || "$(printf '%s\n' "$previous" "$current" | sort -V | tail -1)" != "$current" ]]; then
      echo "plugin-version: skills or MCP configs changed since $base; bump the version (scripts/plugin-version.sh bump)" >&2
      exit 1
    fi
    ;;
  *)
    sed -n '6,9p' "$0" | sed 's/^# \{0,1\}//' >&2
    exit 2
    ;;
esac
