#!/usr/bin/env bash
# Removes everything install.sh added and brings back Omarchy's own workspace widget.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HYPR="$HOME/.config/hypr"
BEGIN="-- >>> split-workspaces (managed by install.sh) >>>"
END="-- <<< split-workspaces <<<"

for cmd in jq hyprctl omarchy; do
  command -v "$cmd" >/dev/null || { echo "Missing required command: $cmd" >&2; exit 1; }
done

ID="$(jq -r .id "$HERE/manifest.json")"

for name in monitors.lua bindings.lua; do
  file="$HYPR/$name"
  if [ -f "$file" ] && grep -qF -- "$BEGIN" "$file"; then
    sed -i "\|$BEGIN|,\|$END|d" "$file"
    echo "Removed the managed block from $file"
  fi
done

omarchy plugin remove "$ID" || true
omarchy plugin enable omarchy.workspaces --section left || true
hyprctl reload
omarchy-restart-shell

echo "Done. Backups of your Hyprland files, if you want them, are the *.bak.split-workspaces files in $HYPR"
