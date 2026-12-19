#!/usr/bin/env bash
# Shared helpers for install.sh and uninstall.sh. Sourced, not run directly.

BEGIN="-- >>> split-workspaces (managed by install.sh) >>>"
END="-- <<< split-workspaces <<<"

LIB_TMPS=()
STAGED=""

lib_cleanup() {
  local f
  for f in "${LIB_TMPS[@]}"; do
    [ -n "$f" ] && rm -f -- "$f"
  done
  return 0
}
trap lib_cleanup EXIT

real_path() { readlink -f -- "$1"; }

# block_state FILE: prints "none", "ok START_LINE END_LINE" or "bad: reason".
# Returns 1 for "bad". Only a file with no markers at all, or exactly one start
# line followed later by exactly one end line, is accepted.
block_state() {
  local file="$1" bl be el ee bn en
  bl=$(grep -cF -- "$BEGIN" "$file" || true)
  be=$(grep -cxF -- "$BEGIN" "$file" || true)
  el=$(grep -cF -- "$END" "$file" || true)
  ee=$(grep -cxF -- "$END" "$file" || true)

  if [ "$bl" -eq 0 ] && [ "$el" -eq 0 ]; then
    echo none
    return 0
  fi
  if [ "$bl" -ne "$be" ] || [ "$el" -ne "$ee" ]; then
    echo "bad: a marker appears inside a longer line"
    return 1
  fi
  if [ "$be" -ne 1 ] || [ "$ee" -ne 1 ]; then
    echo "bad: expected one start and one end marker, found $be start and $ee end"
    return 1
  fi
  bn=$(grep -nxF -- "$BEGIN" "$file" | cut -d: -f1)
  en=$(grep -nxF -- "$END" "$file" | cut -d: -f1)
  if [ "$bn" -ge "$en" ]; then
    echo "bad: the end marker comes before the start marker"
    return 1
  fi
  echo "ok $bn $en"
}

# require_valid FILE: succeeds only for an existing file with a valid marker state.
require_valid() {
  local file="$1" state
  if [ ! -f "$file" ]; then
    echo "Missing $file" >&2
    return 1
  fi
  if ! state=$(block_state "$file"); then
    echo "Refusing to change $file: ${state#bad: }." >&2
    echo "Fix the markers by hand (or restore $file.bak.split-workspaces) and run this again. Nothing was changed." >&2
    return 1
  fi
}

# stage_file FILE [CONTENT]: writes the complete new version of FILE to a temporary
# file next to the real one and sets STAGED to its path. Any existing managed block
# (and the blank line before it) is removed; with CONTENT, a fresh block is added at
# the end. FILE must already have passed require_valid. The live file is not touched.
stage_file() {
  local file="$1" with_block=0 content="" real dir tmp state b e _
  if [ $# -ge 2 ]; then with_block=1; content="$2"; fi
  real=$(real_path "$file")
  dir=$(dirname "$real")
  tmp=$(mktemp "$dir/.$(basename "$real").split-workspaces.XXXXXX")
  LIB_TMPS+=("$tmp")

  state=$(block_state "$real")
  case "$state" in
    ok*)
      read -r _ b e <<<"$state"
      awk -v b="$b" -v e="$e" 'NR == b - 1 && $0 == "" { next } NR >= b && NR <= e { next } { print }' "$real" > "$tmp"
      ;;
    *)
      cat -- "$real" > "$tmp"
      ;;
  esac

  if [ "$with_block" = 1 ]; then
    printf '\n%s\n%s\n%s\n' "$BEGIN" "$content" "$END" >> "$tmp"
    state=$(block_state "$tmp") || true
    case "$state" in
      ok*) ;;
      *) echo "Internal error: the staged $file is not valid" >&2; return 1 ;;
    esac
  else
    if [ "$(block_state "$tmp")" != none ]; then
      echo "Internal error: the staged $file still has markers" >&2
      return 1
    fi
  fi

  chmod --reference="$real" -- "$tmp"
  STAGED="$tmp"
}

# commit_staged FILE STAGED: moves the staged file over the live one (atomic).
commit_staged() { mv -f -- "$2" "$(real_path "$1")"; }

# backup_once FILE: keeps a copy of the original, made only the first time.
backup_once() {
  [ -e "$1.bak.split-workspaces" ] || cp -p -- "$1" "$1.bak.split-workspaces"
}

