#!/usr/bin/env bash
# Copy the Agent Skills from a local checkout of the BalkanID MCP server source into skills/.
#
# Usage: scripts/sync-skills.sh <server-checkout> [<git-ref>]
#
#   <server-checkout>  Path to a local git checkout of the MCP server source. Skills live in its
#                      modules/skills/ folder. The source repository is not public, so only
#                      maintainers with access can run this; nothing here needs credentials.
#   <git-ref>          Optional branch, tag or commit to copy from (for example main). Without
#                      it, the checkout's working tree is copied as-is.
#
# Folders starting with "_" or "." and files directly under modules/skills/ are not skills and
# are not copied. Skills that no longer exist in the source are removed here. The result is
# validated with scripts/validate_skills.py.
set -euo pipefail

usage() {
  sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
}

[[ $# -ge 1 && $# -le 2 ]] || usage
SOURCE="$1"
REF="${2:-}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${REPO_ROOT}/skills"
SRC_DIR="modules/skills"

if [[ ! -d "$SOURCE" ]]; then
  echo "sync-skills: '$SOURCE' is not a directory. Pass the path to a local checkout of the MCP server source." >&2
  exit 1
fi
if ! git -C "$SOURCE" rev-parse --git-dir >/dev/null 2>&1; then
  echo "sync-skills: '$SOURCE' is not a git checkout." >&2
  exit 1
fi

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

if [[ -n "$REF" ]]; then
  if ! COMMIT="$(git -C "$SOURCE" rev-parse --verify --quiet "${REF}^{commit}")"; then
    echo "sync-skills: ref '$REF' not found in '$SOURCE'. Fetch it first (git -C '$SOURCE' fetch)." >&2
    exit 1
  fi
  if ! git -C "$SOURCE" cat-file -e "${COMMIT}:${SRC_DIR}" 2>/dev/null; then
    echo "sync-skills: '$REF' has no ${SRC_DIR}/ folder." >&2
    exit 1
  fi
  git -C "$SOURCE" archive "$COMMIT" "$SRC_DIR" | tar -x -C "$STAGE"
  LABEL="$REF ($COMMIT)"
else
  if [[ ! -d "$SOURCE/$SRC_DIR" ]]; then
    echo "sync-skills: '$SOURCE' has no ${SRC_DIR}/ folder." >&2
    exit 1
  fi
  mkdir -p "$STAGE/$(dirname "$SRC_DIR")"
  cp -R "$SOURCE/$SRC_DIR" "$STAGE/$SRC_DIR"
  COMMIT="$(git -C "$SOURCE" rev-parse HEAD)"
  LABEL="working tree at $COMMIT"
  if [[ -n "$(git -C "$SOURCE" status --porcelain -- "$SRC_DIR")" ]]; then
    LABEL="$LABEL, with uncommitted changes"
  fi
fi

copied=()
mkdir -p "$DEST"
find "$DEST" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
for dir in "$STAGE/$SRC_DIR"/*/; do
  name="$(basename "$dir")"
  case "$name" in _* | .*) continue ;; esac
  [[ -f "$dir/SKILL.md" ]] || continue
  cp -R "$dir" "$DEST/$name"
  copied+=("$name")
done

if [[ ${#copied[@]} -eq 0 ]]; then
  echo "sync-skills: no skills found in the source." >&2
  exit 1
fi

echo "sync-skills: copied ${#copied[@]} skill(s) from $LABEL: ${copied[*]}"
python3 "${REPO_ROOT}/scripts/validate_skills.py"
echo "sync-skills: if skills/ changed, run scripts/plugin-version.sh bump and open a pull request."
