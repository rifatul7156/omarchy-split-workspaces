#!/usr/bin/env bash
# Checks how install.sh and uninstall.sh treat the markers in the Hyprland files.
# Safe to run: it works in a temporary HOME and stubs the omarchy and hyprctl commands.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
export HOME="$T/home"
HYPR="$HOME/.config/hypr"
mkdir -p "$HYPR" "$T/bin" "$T/snap"

for c in omarchy omarchy-shell omarchy-restart-shell; do
  printf '#!/bin/sh\nexit 0\n' > "$T/bin/$c"
done
printf '#!/bin/sh\n[ "$1" = clients ] && echo "[]"\nexit 0\n' > "$T/bin/hyprctl"
chmod +x "$T/bin/"*
export PATH="$T/bin:$PATH"

BEGIN="-- >>> split-workspaces (managed by install.sh) >>>"
END="-- <<< split-workspaces <<<"
pass=0; fail=0
check() { if "$@"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "  FAILED: $*"; fi; }
say() { echo "== $1"; }
fails() { ! "$@"; }

reset() {
  rm -f "$HYPR/monitors.lua" "$HYPR/bindings.lua" "$HYPR"/*.bak.split-workspaces "$HYPR"/.*.split-workspaces.*
  printf '%s\n' '-- my monitors' 'hl.monitor({ output = "DP-1" })' > "$HYPR/monitors.lua"
  printf '%s\n' '-- my bindings' 'o.bind("SUPER + T", "Terminal", "xterm")' > "$HYPR/bindings.lua"
  cp "$HYPR/monitors.lua" "$T/orig-monitors.lua"
  cp "$HYPR/bindings.lua" "$T/orig-bindings.lua"
}
snapshot() { cp "$HYPR/monitors.lua" "$T/snap/monitors.lua"; cp "$HYPR/bindings.lua" "$T/snap/bindings.lua"; }
unchanged() { cmp -s "$HYPR/monitors.lua" "$T/snap/monitors.lua" && cmp -s "$HYPR/bindings.lua" "$T/snap/bindings.lua"; }
no_leftovers() { ! ls "$HYPR"/.*.split-workspaces.* >/dev/null 2>&1; }
no_backups() { [ ! -e "$HYPR/monitors.lua.bak.split-workspaces" ] && [ ! -e "$HYPR/bindings.lua.bak.split-workspaces" ]; }
do_install()   { bash "$HERE/install.sh" --left A --right B </dev/null >/dev/null 2>&1; }
do_uninstall() { bash "$HERE/uninstall.sh" >/dev/null 2>&1; }

say "install, then uninstall: the original comes back and lines added after the block stay"
reset; do_install
check grep -qxF -- "$BEGIN" "$HYPR/monitors.lua"
check grep -qxF -- "$BEGIN" "$HYPR/bindings.lua"
echo '-- added later' >> "$HYPR/monitors.lua"
echo '-- added later' >> "$HYPR/bindings.lua"
do_uninstall
check cmp -s <(cat "$T/orig-monitors.lua"; echo '-- added later') "$HYPR/monitors.lua"
check cmp -s <(cat "$T/orig-bindings.lua"; echo '-- added later') "$HYPR/bindings.lua"
check no_leftovers

say "installing twice keeps exactly one block in each file"
reset; do_install; do_install
check test "$(grep -cxF -- "$BEGIN" "$HYPR/monitors.lua")" = 1
check test "$(grep -cxF -- "$BEGIN" "$HYPR/bindings.lua")" = 1

say "uninstall on files without a block leaves them alone"
reset; snapshot
check do_uninstall
check unchanged

expect_refusal() {   # $1 = description; the broken monitors.lua is read from stdin
  say "$1"
  reset
  cat > "$HYPR/monitors.lua"
  snapshot
  check fails do_uninstall
  check unchanged
  check fails do_install
  check unchanged
  check no_backups
  check no_leftovers
}

expect_refusal "start marker without an end marker" <<EOF
-- mine
$BEGIN
o.workspaces.reconcile = function() end
-- rules I added after
hl.workspace_rule({ workspace = "9", monitor = "DP-1" })
EOF

expect_refusal "end marker without a start marker" <<EOF
-- mine
$END
-- more
EOF

expect_refusal "end marker before start marker" <<EOF
$END
-- mine
$BEGIN
EOF

expect_refusal "two blocks" <<EOF
$BEGIN
a
$END
-- mine
$BEGIN
b
$END
EOF

expect_refusal "marker inside a longer line" <<EOF
-- mine
x $BEGIN
$END
EOF

say "a broken bindings.lua stops the install before monitors.lua is touched"
reset
printf '%s\n' "$BEGIN" 'o.bind("SUPER + X", "x", "x")' > "$HYPR/bindings.lua"
snapshot
check fails do_install
check unchanged
check no_backups

say "symlinked files stay symlinks"
reset
mkdir -p "$T/dotfiles"
mv "$HYPR/monitors.lua" "$T/dotfiles/monitors.lua"
ln -s "$T/dotfiles/monitors.lua" "$HYPR/monitors.lua"
do_install
check test -L "$HYPR/monitors.lua"
check grep -qxF -- "$BEGIN" "$T/dotfiles/monitors.lua"

echo
say "install asks first: declining changes nothing, accepting installs, --yes skips the question"
ask_install() { printf '%s\n' "$1" | SPLIT_WS_ASK=1 bash "$HERE/install.sh" --left A --right B >/dev/null 2>&1; }
yes_install() { SPLIT_WS_ASK=1 bash "$HERE/install.sh" --yes --left A --right B </dev/null >/dev/null 2>&1; }
reset; snapshot
check fails ask_install n
check unchanged
check no_backups
check fails ask_install ""
check unchanged
reset
check ask_install y
check grep -qxF -- "$BEGIN" "$HYPR/monitors.lua"
reset
check yes_install
check grep -qxF -- "$BEGIN" "$HYPR/bindings.lua"

echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
