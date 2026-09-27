#!/bin/bash

# Re-applies personal Omarchy customizations. Safe to re-run.
# Files Omarchy rewrites itself (shell.json, hypr/*.lua) are edited in place,
# never symlinked: its migrations replace them via tmp+mv, which would
# silently turn a symlink back into a plain file.

set -e

OMARCHY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHELL_JSON="$HOME/.config/omarchy/shell.json"
AUTOSTART="$HOME/.config/hypr/autostart.lua"
PLUGIN_TARGET="$HOME/.config/omarchy/plugins/sahv.monitor"
MONITOR_OFF_STATE="$HOME/.local/state/omarchy/monitor-off-timeout"
NEVER_LOCK=315360000

echo "Applying Omarchy customizations..."

command -v hypridle >/dev/null 2>&1 || omarchy pkg add hypridle

mkdir -p "$HOME/.local/bin" "$HOME/.config/omarchy/plugins"
ln -sfn "$OMARCHY_DIR/bin/omarchy-monitor-off-set" "$HOME/.local/bin/omarchy-monitor-off-set"

if [ -d "$PLUGIN_TARGET" ] && [ ! -L "$PLUGIN_TARGET" ]; then
  echo "Skipping plugin link: $PLUGIN_TARGET is a real directory. Move it aside and re-run."
else
  ln -sfn "$OMARCHY_DIR/plugins/sahv.monitor" "$PLUGIN_TARGET"
fi

omarchy toggle screensaver-off on

# Omarchy's idle lock also turns the display off; hypridle owns that instead.
if [ -f "$SHELL_JSON" ] && ! jq -e ".idle.lock == $NEVER_LOCK" "$SHELL_JSON" >/dev/null; then
  tmp=$(mktemp)
  jq ".idle.lock = $NEVER_LOCK" "$SHELL_JSON" >"$tmp" && mv "$tmp" "$SHELL_JSON"
fi

mkdir -p "$(dirname "$AUTOSTART")"
touch "$AUTOSTART"
grep -Fqx 'o.launch_on_start("hypridle")' "$AUTOSTART" ||
  printf '%s\n' 'o.launch_on_start("hypridle")' >>"$AUTOSTART"

# Swap the stock Display widget for the clone. Needs a running shell.
if ! omarchy plugin list --json 2>/dev/null | jq -e 'any(.[]; .id == "sahv.monitor" and .enabled)' >/dev/null; then
  omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
  sleep 1
  omarchy plugin enable sahv.monitor >/dev/null 2>&1 ||
    echo "Could not enable sahv.monitor (is the Omarchy shell running?). Run: omarchy plugin enable sahv.monitor"
fi

# Regenerates hypridle.conf and (re)starts hypridle, keeping any saved choice.
omarchy-monitor-off-set "$(cat "$MONITOR_OFF_STATE" 2>/dev/null || echo 3600)"

echo "Omarchy customizations applied."
