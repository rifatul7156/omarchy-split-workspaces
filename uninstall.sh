#!/usr/bin/env bash
# Removes everything install.sh added and brings back Omarchy's own workspace widget.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib.sh"

HYPR="$HOME/.config/hypr"
FILES=("$HYPR/monitors.lua" "$HYPR/bindings.lua")

for cmd in jq hyprctl omarchy; do
  command -v "$cmd" >/dev/null || { echo "Missing required command: $cmd" >&2; exit 1; }
done

ID="$(jq -r .id "$HERE/manifest.json")"

# 1. Check both files before changing anything.
for f in "${FILES[@]}"; do
  if [ -f "$f" ]; then
    require_valid "$f" || exit 1
  fi
done

# 2. Build a copy of each file that has a block, without the block.
TARGETS=(); STAGES=()
for f in "${FILES[@]}"; do
  if [ -f "$f" ] && [ "$(block_state "$f")" != none ]; then
    stage_file "$f"
    TARGETS+=("$f"); STAGES+=("$STAGED")
  fi
done

# 3. Replace the live files.
for i in "${!TARGETS[@]}"; do
  commit_staged "${TARGETS[$i]}" "${STAGES[$i]}"
  echo "Removed the managed block from ${TARGETS[$i]}"
done

omarchy plugin remove "$ID" || true
omarchy plugin enable omarchy.workspaces --section left || true
hyprctl reload
omarchy-restart-shell

echo "Done. Backups of your Hyprland files, if you want them, are the *.bak.split-workspaces files in $HYPR"

