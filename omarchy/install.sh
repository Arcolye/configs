#!/bin/bash

# Re-applies personal Omarchy customizations. Safe to re-run.
# Only files Omarchy never rewrites on its own are symlinked. shell.json and
# autostart.lua are edited in place: Omarchy replaces files like these via
# tmp+mv, which would silently turn a symlink back into a plain file.

set -e

OMARCHY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHELL_JSON="$HOME/.config/omarchy/shell.json"
AUTOSTART="$HOME/.config/hypr/autostart.lua"
PLUGIN_DIR="$HOME/.config/omarchy/plugins"
MONITOR_OFF_STATE="$HOME/.local/state/omarchy/monitor-off-timeout"
HYPR_TOGGLES="$HOME/.local/state/omarchy/toggles/hypr"
NEVER_LOCK=315360000
CLOCK_FORMAT="h:mm AP"

# Symlinks a repo file into place, backing up a differing file it replaces.
link_file() {
  local source="$1" target="$2"
  mkdir -p "$(dirname "$target")"
  if [ -f "$target" ] && [ ! -L "$target" ] && ! cmp -s "$source" "$target"; then
    mv "$target" "$target.bak.$(date +%s)"
    echo "Backed up existing $target"
  fi
  ln -sfn "$source" "$target"
}

plugin_enabled() {
  omarchy plugin list --json 2>/dev/null | jq -e --arg id "$1" 'any(.[]; .id == $id and .enabled)' >/dev/null
}

echo "Applying Omarchy customizations..."

command -v hypridle >/dev/null 2>&1 || omarchy pkg add hypridle

link_file "$OMARCHY_DIR/bin/omarchy-monitor-off-set" "$HOME/.local/bin/omarchy-monitor-off-set"
link_file "$OMARCHY_DIR/bin/omarchy-monitor-toggle" "$HOME/.local/bin/omarchy-monitor-toggle"
link_file "$OMARCHY_DIR/bin/omarchy-workspace-layout-toggle" "$HOME/.local/bin/omarchy-workspace-layout-toggle"
link_file "$OMARCHY_DIR/bin/steam-desktop-sync" "$HOME/.local/bin/steam-desktop-sync"
link_file "$OMARCHY_DIR/hypr/looknfeel.lua" "$HOME/.config/hypr/looknfeel.lua"
link_file "$OMARCHY_DIR/starship.toml" "$HOME/.config/starship.toml"

# Copied, not linked: Omarchy's toggle loader only picks up regular files.
mkdir -p "$HYPR_TOGGLES"
install -m 644 "$OMARCHY_DIR/hypr/sahv-monitors-disabled.lua" "$HYPR_TOGGLES/sahv-monitors-disabled.lua"

mkdir -p "$PLUGIN_DIR"
for plugin in "$OMARCHY_DIR"/plugins/*/; do
  plugin="${plugin%/}"
  target="$PLUGIN_DIR/$(basename "$plugin")"
  if [ -d "$target" ] && [ ! -L "$target" ]; then
    echo "Skipping plugin link: $target is a real directory. Move it aside and re-run."
  else
    ln -sfn "$plugin" "$target"
  fi
done

omarchy toggle screensaver-off on

# Steam games as launcher entries, kept in sync by a user path unit. Units are
# copied, not linked, so systemctl enable treats them as ordinary unit files.
# The watcher waits harmlessly if Steam isn't installed yet.
SYSTEMD_USER="$HOME/.config/systemd/user"
mkdir -p "$SYSTEMD_USER"
install -m 644 "$OMARCHY_DIR"/systemd/steam-desktop-sync.{service,path} "$SYSTEMD_USER/"
systemctl --user daemon-reload
systemctl --user enable --now steam-desktop-sync.path >/dev/null 2>&1 || true
"$HOME/.local/bin/steam-desktop-sync"

mkdir -p "$(dirname "$AUTOSTART")"
touch "$AUTOSTART"
grep -Fqx 'o.launch_on_start("hypridle")' "$AUTOSTART" ||
  printf '%s\n' 'o.launch_on_start("hypridle")' >>"$AUTOSTART"
grep -Fqx 'o.launch_on_start("omarchy-monitor-toggle --watch")' "$AUTOSTART" ||
  printf '%s\n' 'o.launch_on_start("omarchy-monitor-toggle --watch")' >>"$AUTOSTART"
# Start the watcher in the running session too; it exits if already running.
hyprctl dispatch 'hl.dsp.exec_cmd([[uwsm-app -- omarchy-monitor-toggle --watch]])' >/dev/null 2>&1 || true

# Plugins. Enabling goes through the running shell, which writes shell.json
# itself, so this runs before the direct shell.json edits below. The rescan
# picks up plugin directories linked above.
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
sleep 1

if ! plugin_enabled sahv.monitor; then
  omarchy plugin enable sahv.monitor >/dev/null 2>&1 ||
    echo "Could not enable sahv.monitor (is the Omarchy shell running?). Run: omarchy plugin enable sahv.monitor"
fi

if ! plugin_enabled omarchy.tailscale; then
  omarchy plugin enable omarchy.tailscale --section right --before omarchy.agents >/dev/null 2>&1 ||
    omarchy plugin enable omarchy.tailscale --section right >/dev/null 2>&1 ||
    echo "Could not enable omarchy.tailscale (is the Omarchy shell running?). Run: omarchy plugin enable omarchy.tailscale"
fi

# Omarchy's idle lock also turns the display off; hypridle owns that instead.
SHELL_JSON_EDIT='.idle.lock = $lock | (.bar.layout[][] | select(.id == "omarchy.clock") | .format) = $clock'
if [ -f "$SHELL_JSON" ]; then
  tmp=$(mktemp)
  jq --argjson lock "$NEVER_LOCK" --arg clock "$CLOCK_FORMAT" "$SHELL_JSON_EDIT" "$SHELL_JSON" >"$tmp"
  if cmp -s "$tmp" "$SHELL_JSON"; then rm -f "$tmp"; else mv "$tmp" "$SHELL_JSON"; fi
fi

# Regenerates hypridle.conf and (re)starts hypridle, keeping any saved choice.
omarchy-monitor-off-set "$(cat "$MONITOR_OFF_STATE" 2>/dev/null || echo 3600)"

echo "Omarchy customizations applied."
