#!/bin/bash
# Run by install_config.sh after herdr-app's files are installed (not copied
# into ~/.config). recent-tabs has "place": "none", so no layout loads it; open
# it once as a kept window (see its mod.json) and Herdr reopens it every start.
command -v herdr-app >/dev/null 2>&1 || { echo "  note      herdr-app not on PATH; run: herdr-app do mod.open --name recent-tabs"; exit 0; }
if herdr-app status 2>/dev/null | grep -q '"recent-tabs"'; then exit 0; fi
if herdr-app do mod.open --name recent-tabs >/dev/null 2>&1; then
  echo "  opened    recent-tabs (kept window)"
else
  echo "  note      Herdr App isn't running; start it, then re-run ./install_config.sh herdr-app"
fi
