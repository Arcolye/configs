#!/bin/bash
# Copy app configs from config/<app>/ into ~/.config/<app>/, app by app.
#
#   ./install_config.sh                  every app under config/
#   ./install_config.sh herdr-app        just these apps
#   ./install_config.sh --dry-run ...    show what would change
#   ./install_config.sh --force ...      also overwrite files changed since the last install
#
# Files are copied, not symlinked, and never clobbered blindly:
#   - Missing files are copied in.
#   - A file is only replaced if it still matches what this script last
#     installed (recorded in $MANIFEST), so edits made in place by you or by
#     the app are kept and reported as conflicts. --force replaces them anyway.
#   - Anything replaced is first backed up under $BACKUP_ROOT/<time>/.
#   - <name>.merge.json is deep-merged into the app's <name>.json (repo keys
#     win, everything else the app wrote is kept). If <name>.json doesn't
#     exist yet it is skipped, so the app can write its own defaults first.
#   - config/<app>/post-install.sh, if present, runs after that app's files are
#     installed (it is not copied). Used to open Herdr's recent-tabs mod.
#   - An app is skipped until ~/.config/<app> exists (launch it once first).

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_ROOT="$SCRIPT_DIR/config"
DEST_ROOT="${XDG_CONFIG_HOME:-$HOME/.config}"
MANIFEST="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/config-installed.tsv"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_ROOT="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/config-backups"

FORCE=0
DRY=0
APPS=()
for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    --dry-run|-n) DRY=1 ;;
    -h|--help) sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "Unknown option: $arg" >&2; exit 1 ;;
    *) APPS+=("${arg%/}") ;;
  esac
done

if [ ${#APPS[@]} -eq 0 ]; then
  for dir in "$SRC_ROOT"/*/; do
    [ -d "$dir" ] && APPS+=("$(basename "$dir")")
  done
fi

hash_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

recorded_hash() {
  [ -f "$MANIFEST" ] || return 0
  awk -F'\t' -v p="$1" '$1 == p { print $2 }' "$MANIFEST"
}

record() {
  [ "$DRY" -eq 1 ] && return 0
  mkdir -p "$(dirname "$MANIFEST")"
  touch "$MANIFEST"
  local tmp
  tmp="$(mktemp)"
  awk -F'\t' -v p="$1" '$1 != p' "$MANIFEST" >"$tmp"
  printf '%s\t%s\n' "$1" "$2" >>"$tmp"
  mv "$tmp" "$MANIFEST"
}

# Back up to the state dir, not next to the file, so apps that load every
# file in a folder (mods, plugins) never see the backup.
backup() {
  local dest="$1" rel="$2"
  mkdir -p "$(dirname "$BACKUP_ROOT/$STAMP/$rel")"
  cp -p "$dest" "$BACKUP_ROOT/$STAMP/$rel"
  BACKED_UP=1
}

say() { printf '  %-9s %s\n' "$1" "$2"; }

install_file() {
  local src="$1" dest="$2" rel="$3"
  local src_hash dest_hash last
  src_hash="$(hash_file "$src")"

  if [ ! -e "$dest" ]; then
    say "new" "$rel"
    if [ "$DRY" -eq 0 ]; then
      mkdir -p "$(dirname "$dest")"
      cp "$src" "$dest"
    fi
    record "$rel" "$src_hash"
    return
  fi

  dest_hash="$(hash_file "$dest")"
  if [ "$src_hash" = "$dest_hash" ]; then
    record "$rel" "$src_hash"
    return
  fi

  last="$(recorded_hash "$rel")"
  if [ "$dest_hash" = "$last" ]; then
    say "update" "$rel"
    [ "$DRY" -eq 0 ] && cp "$src" "$dest"
    record "$rel" "$src_hash"
  elif [ "$FORCE" -eq 1 ]; then
    say "force" "$rel (backed up)"
    if [ "$DRY" -eq 0 ]; then
      backup "$dest" "$rel"
      cp "$src" "$dest"
    fi
    record "$rel" "$src_hash"
  else
    say "conflict" "$rel changed outside this repo; kept it (diff -u $dest $src)"
    CONFLICTS=$((CONFLICTS + 1))
  fi
}

merge_json() {
  local src="$1" dest="$2" rel="$3"
  if [ ! -f "$dest" ]; then
    say "skip" "$rel doesn't exist yet; launch the app once, then re-run"
    return
  fi
  if ! command -v jq >/dev/null 2>&1; then
    say "skip" "$rel needs jq to merge"
    return
  fi

  local tmp
  tmp="$(mktemp)"
  if ! jq -S --slurpfile ours "$src" '. * $ours[0]' "$dest" >"$tmp"; then
    rm -f "$tmp"
    say "error" "$rel couldn't be merged (invalid JSON?)"
    CONFLICTS=$((CONFLICTS + 1))
    return
  fi

  if [ "$(jq -S . "$dest")" = "$(cat "$tmp")" ]; then
    rm -f "$tmp"
    return
  fi

  say "merge" "$rel (backed up)"
  if [ "$DRY" -eq 0 ]; then
    backup "$dest" "$rel"
    # Keep the app's key order: rewrite from the unsorted merge.
    jq --slurpfile ours "$src" '. * $ours[0]' "$dest" >"$tmp"
    cat "$tmp" >"$dest"
  fi
  rm -f "$tmp"
}

CONFLICTS=0
BACKED_UP=0
for app in "${APPS[@]}"; do
  src_dir="$SRC_ROOT/$app"
  dest_dir="$DEST_ROOT/$app"
  if [ ! -d "$src_dir" ]; then
    echo "$app: no config/$app in this repo" >&2
    CONFLICTS=$((CONFLICTS + 1))
    continue
  fi
  if [ ! -d "$dest_dir" ]; then
    echo "$app: skipped, $dest_dir doesn't exist (launch the app once first)"
    continue
  fi

  echo "$app:"
  while IFS= read -r -d '' src; do
    rel="${src#"$SRC_ROOT"/}"
    case "$src" in
      *.merge.json)
        target="${rel%.merge.json}.json"
        merge_json "$src" "$DEST_ROOT/$target" "$target"
        ;;
      *)
        install_file "$src" "$DEST_ROOT/$rel" "$rel"
        ;;
    esac
  done < <(find "$src_dir" -type f ! -name '.DS_Store' ! -name post-install.sh -print0 | sort -z)

  if [ "$DRY" -eq 0 ] && [ -x "$src_dir/post-install.sh" ]; then
    "$src_dir/post-install.sh" || true
  fi
done

if [ "$CONFLICTS" -gt 0 ]; then
  echo "$CONFLICTS file(s) left alone. Copy them back into config/ to keep the live version, or re-run with --force."
fi
[ "$DRY" -eq 1 ] && echo "(dry run: nothing written)"
[ "$BACKED_UP" -eq 1 ] && echo "Backups: $BACKUP_ROOT/$STAMP"
exit 0
