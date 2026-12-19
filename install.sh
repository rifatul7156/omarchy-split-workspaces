#!/usr/bin/env bash
# Split workspaces for two-monitor Omarchy 4.5+: left monitor 1-5, right monitor 6-10.
# Usage: ./install.sh [--left NAME] [--right NAME] [--dry-run] [--yes]
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib.sh"

SRC="$HERE"
HYPR="$HOME/.config/hypr"

usage() {
  echo "Usage: ./install.sh [--left NAME] [--right NAME] [--dry-run] [--yes]"
  echo "  Monitors are detected automatically (left-most gets 1-5, next gets 6-10)."
}

LEFT=""; RIGHT=""; DRY=0; YES=0
while [ $# -gt 0 ]; do
  case "$1" in
    --left)  LEFT="${2:?--left needs a monitor name}"; shift 2 ;;
    --right) RIGHT="${2:?--right needs a monitor name}"; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    -y|--yes) YES=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done

for cmd in jq hyprctl omarchy; do
  command -v "$cmd" >/dev/null || { echo "Missing required command: $cmd" >&2; exit 1; }
done

ID="$(jq -r .id "$SRC/manifest.json")"
DEST="$HOME/.config/omarchy/plugins/$ID"

# Detect the monitors, sorted left to right.
if [ -z "$LEFT" ] || [ -z "$RIGHT" ]; then
  mapfile -t NAMES < <(hyprctl monitors -j | jq -r '[.[] | select(.disabled != true)] | sort_by(.x, .y) | .[].name')
  if [ "${#NAMES[@]}" -ne 2 ]; then
    echo "Found ${#NAMES[@]} monitor(s): ${NAMES[*]:-none}. This installer needs exactly 2." >&2
    echo "Pass them yourself with --left NAME --right NAME." >&2
    exit 1
  fi
  LEFT="${NAMES[0]}"; RIGHT="${NAMES[1]}"
fi

echo "Left monitor:  $LEFT  (workspaces 1-5)"
echo "Right monitor: $RIGHT  (workspaces 6-10)"

run() { if [ "$DRY" = 1 ]; then echo "[dry-run] $*"; else "$@"; fi; }

MON_FILE="$HYPR/monitors.lua"
BIND_FILE="$HYPR/bindings.lua"

# 1. Check both Hyprland files before changing anything.
require_valid "$MON_FILE" || exit 1
require_valid "$BIND_FILE" || exit 1

# Ask before changing anything, unless --yes or --dry-run, or there is no terminal to ask on.
if [ "$DRY" != 1 ] && [ "$YES" != 1 ] && { [ -t 0 ] || [ "${SPLIT_WS_ASK:-0}" = 1 ]; }; then
  cat <<MSG

This will:
  - add a marked block to $MON_FILE
    (pins workspaces 1-5 to $LEFT and 6-10 to $RIGHT)
  - add a marked block to $BIND_FILE
    (Super + 1..0 and Super + Shift + 1..0)
  - back up both files once, as *.bak.split-workspaces
  - switch the bar from omarchy.workspaces to this plugin and reload Hyprland

Undo any time with: bash $HERE/uninstall.sh
MSG
  read -r -p "Proceed? [y/N] " answer || answer=""
  case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "Cancelled. Nothing was changed."; exit 1 ;;
  esac
fi

MON_BLOCK=$(cat <<LUA
-- Global workspace numbers: 1-5 on $LEFT, 6-10 on $RIGHT.
-- Stops Omarchy renumbering workspaces into per-monitor blocks (recheck after updates).
o.workspaces.reconcile = function() end

local left, right = "$LEFT", "$RIGHT"

for i = 1, 5 do
  hl.workspace_rule({ workspace = tostring(i), monitor = left, persistent = true, default = (i == 1) })
end
for i = 6, 10 do
  hl.workspace_rule({ workspace = tostring(i), monitor = right, persistent = true, default = (i == 6) })
end
LUA
)

BIND_BLOCK=$(cat <<'LUA'
-- Super + 1..0 go to the global workspace numbers.
for n = 1, 10 do
  local key = "code:" .. tostring(n + 9)
  local ws = tostring(n)
  o.rebind("SUPER + " .. key, "Switch to workspace " .. ws, hl.dsp.focus({ workspace = ws }))
  o.rebind("SUPER + SHIFT + " .. key, "Move window to workspace " .. ws, hl.dsp.window.move({ workspace = ws }))
end
LUA
)

# 2. Build the complete new files next to the live ones. Nothing live changes yet.
if [ "$DRY" != 1 ]; then
  stage_file "$MON_FILE" "$MON_BLOCK";   MON_NEW="$STAGED"
  stage_file "$BIND_FILE" "$BIND_BLOCK"; BIND_NEW="$STAGED"
fi

# 3. The bar widget.
if [ "$HERE" = "$DEST" ]; then
  echo "Plugin already in place at $DEST"
elif [ "$DRY" = 1 ]; then
  echo "[dry-run] would install plugin $ID to $DEST"
else
  mkdir -p "$DEST"
  cp "$SRC/manifest.json" "$SRC/Workspaces.qml" "$SRC/install.sh" "$SRC/lib.sh" "$SRC/uninstall.sh" "$DEST/"
fi

# 4. Replace the live Hyprland files, keeping a one-time backup of each.
if [ "$DRY" = 1 ]; then
  echo "[dry-run] would update $MON_FILE"
  echo "[dry-run] would update $BIND_FILE"
else
  backup_once "$MON_FILE"
  backup_once "$BIND_FILE"
  commit_staged "$MON_FILE" "$MON_NEW"
  commit_staged "$BIND_FILE" "$BIND_NEW"
fi

# 5. Switch the bar over.
run omarchy plugin disable omarchy.workspaces || true
run omarchy-shell shell rescanPlugins
run omarchy plugin enable "$ID" --section left
run hyprctl reload

# 6. Move windows left on workspaces above 10 (from per-monitor numbering) down to the same slot.
if [ "$DRY" != 1 ]; then
  sleep 1
  hyprctl clients -j | jq -r '.[] | select(.workspace.id > 10) | "\(.address) \(.workspace.id)"' | while read -r addr id; do
    hyprctl dispatch "hl.dsp.window.move({ workspace = \"$(( (id - 1) % 10 + 1 ))\", follow = false, window = \"address:$addr\" })" >/dev/null
  done
  hyprctl dispatch 'hl.dsp.focus({ workspace = "6" })' >/dev/null
  hyprctl dispatch 'hl.dsp.focus({ workspace = "1" })' >/dev/null
fi

echo "Done. Check with: hyprctl workspaces | grep -E '^workspace'"
echo "Restarting the bar to finish..."
run omarchy-restart-shell

