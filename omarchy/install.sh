#!/bin/bash

# Re-applies personal Omarchy customizations. Safe to re-run.
# Only files Omarchy never rewrites on its own are symlinked. shell.json and
# autostart.lua are edited in place: Omarchy replaces files like these via
# tmp+mv, which would silently turn a symlink back into a plain file.

set -e

OMARCHY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHELL_JSON="$HOME/.config/omarchy/shell.json"
AUTOSTART="$HOME/.config/hypr/autostart.lua"
BINDINGS="$HOME/.config/hypr/bindings.lua"
PLUGIN_DIR="$HOME/.config/omarchy/plugins"
MONITOR_OFF_STATE="$HOME/.local/state/omarchy/monitor-off-timeout"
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
link_file "$OMARCHY_DIR/hypr/looknfeel.lua" "$HOME/.config/hypr/looknfeel.lua"
link_file "$OMARCHY_DIR/starship.toml" "$HOME/.config/starship.toml"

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

mkdir -p "$(dirname "$AUTOSTART")"
touch "$AUTOSTART"
grep -Fqx 'o.launch_on_start("hypridle")' "$AUTOSTART" ||
  printf '%s\n' 'o.launch_on_start("hypridle")' >>"$AUTOSTART"

# SUPER+SPACE goes straight to sahv.menu's GlobalShortcut in the running
# shell, skipping the ~55ms `omarchy-menu toggle` command chain.
touch "$BINDINGS"
grep -Fq 'hl.dsp.global("sahv:menu")' "$BINDINGS" || cat >>"$BINDINGS" <<'LUA'

-- SUPER+SPACE goes straight to the sahv.menu plugin's GlobalShortcut in the
-- running shell (~/.dotfiles/omarchy/plugins/sahv.menu), skipping the ~55ms
-- `omarchy-menu toggle` command chain. Does nothing if sahv.menu is disabled.
hl.unbind("SUPER + SPACE")
o.bind("SUPER + SPACE", "Omarchy menu", hl.dsp.global("sahv:menu"))
LUA

# Plugins. Enabling goes through the running shell, which writes shell.json
# itself, so this runs before the direct shell.json edits below. The rescan
# picks up plugin directories linked above.
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
sleep 1

if ! plugin_enabled sahv.monitor; then
  omarchy plugin enable sahv.monitor >/dev/null 2>&1 ||
    echo "Could not enable sahv.monitor (is the Omarchy shell running?). Run: omarchy plugin enable sahv.monitor"
fi

# Wraps the stock Omarchy menu; see plugins/sahv.menu/Menu.qml.
if ! plugin_enabled sahv.menu; then
  omarchy plugin enable sahv.menu >/dev/null 2>&1 ||
    echo "Could not enable sahv.menu (is the Omarchy shell running?). Run: omarchy plugin enable sahv.menu"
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
