# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Personal dotfiles and dev environment configuration repo. Manages shell, git, tmux, and keyboard configs across macOS and Linux.

## Setup Commands

```bash
# macOS full setup
./install_mac.sh

# Ubuntu/Debian full setup
./install_apt.sh

# Link dotfiles only (idempotent)
./link_dotfiles.sh

# Reload shell after changes
source ~/.zshrc
```

## Architecture

- **`dotfiles/`** — Shell, git, and tmux configs installed by `link_dotfiles.sh`
- **`scripts/`** — Helper scripts auto-sourced by zshrc (glob `~/.configs/scripts/*.sh`)
- **`config/`** — Mirrors `~/.config/`, one folder per app (e.g. `config/herdr-app/mods/recent-tabs/`). `install_config.sh [--dry-run] [--force] [app...]` copies them in (called from `link_dotfiles.sh`). Files are copied, not symlinked, and only replaced if they still match what the script last installed (hashes in `~/.local/state/dotfiles/config-installed.tsv`); anything edited in place is reported as a conflict and left alone unless `--force`. `<name>.merge.json` is jq deep-merged into the app's `<name>.json` instead of replacing it, so app defaults from newer releases survive (used for Herdr App's `keys.json`). Apps are skipped until `~/.config/<app>` exists. Backups go to `~/.local/state/dotfiles/config-backups/<time>/`, never next to the file. Only commit files the app doesn't generate (e.g. not a mod's `gpui-kit.d.ts`/`jsconfig.json`).
  - `herdr-app/`: the `recent-tabs` + `recent-tabs-switcher` mods (MRU ctrl-tab switcher) and their bindings in `keys.merge.json`.
- **`install_mac.sh` / `install_apt.sh`** — Platform-specific installers (Homebrew on mac, apt on Debian); both call `link_dotfiles.sh`
- **`karabiner.json`** — macOS keyboard remapping (caps→ctrl/esc, command tap overrides)
- **`omarchy/`** — Omarchy customizations, applied by `omarchy/install.sh` (called from `install_omarchy.sh`, safe to re-run): hypridle-based monitor-off with no screensaver or auto-lock (timeout set with `bin/omarchy-monitor-off-set <seconds>`), the `sahv.monitor` Display panel on the bar in place of the stock `omarchy.monitor` (a clone of Omarchy 4.6's panel, its changes marked `// sahv:`, regrouped into three parts: the layout map at the top, which also picks a display, with switched-off displays as dimmed tiles beneath it; a framed group for the picked display (hero with an on/off switch, brightness, scale, resolution, refresh); then the settings for every display (text size and an "Auto Monitor Off" slider). To pick up upstream changes, re-clone from `/usr/share/omarchy/shell/plugins/panels/monitor/` and re-apply those), `bin/sahv-monitor-switch on|off|list <output>` behind the switch (turns the output off live via `hyprctl eval`, refuses the last monitor that's on, and lists it in `~/.local/state/omarchy/sahv-monitors-off`), `hypr/sahv-monitors-off.lua` (copied into `~/.local/state/omarchy/toggles/hypr/`, since Omarchy's toggle loader skips symlinks: re-applies the list on every config load and, only on `hyprland.start`, turns them all back on and clears the list if no monitor is left on; nothing turns a monitor back on mid-session, by design). Input switches and HDMI power-off can't be detected here (the HDMI LG keeps answering DDC/CI in standby), so switching a monitor off is manual. `hypr/looknfeel.lua`, a minimal `starship.toml`, bar tweaks (12-hour clock, Tailscale widget), and Steam games in the app launcher (`bin/steam-desktop-sync` writes `~/.local/share/applications/steam-game-<appid>.desktop` per installed game, launching via `steam://rungameid/`; the `systemd/steam-desktop-sync.path` user unit, copied into `~/.config/systemd/user/`, re-runs it when `~/.local/share/Steam/steamapps` changes). Files Omarchy only overwrites on a manual `omarchy refresh` (`bin/`, `plugins/`, `hypr/looknfeel.lua`, `starship.toml`) are symlinked into place. Files Omarchy rewrites itself (`~/.config/omarchy/shell.json`, `~/.config/hypr/hyprland.lua`, `autostart.lua`) are edited in place by the installer and must never be symlinked, since Omarchy migrations replace them via tmp+mv. The plugin symlink disables hot-reload, so run `omarchy restart shell` after editing it.

Most dotfiles are managed via symlinks, not copies. `link_dotfiles.sh` creates:
- `~/.zshrc` as a local entrypoint that sources `dotfiles/zshrc`
- A guarded block appended to `~/.bashrc` that sources `dotfiles/bashrc` (works alongside Omarchy-managed bashrc content)
- `~/.tmux.conf` → `dotfiles/tmux.conf`
- `~/.gitconfig` → `dotfiles/gitconfig`
- `~/.oh-my-zsh/themes/sahv.zsh-theme` → `dotfiles/sahv.zsh-theme`
- `~/.config/karabiner/karabiner.json` → `karabiner.json` when Karabiner-Elements is installed

## Tool Stack

Zsh (Oh My Zsh), tmux, mise (version manager), fzf, neovim, VSCode. Git aliases use fzf for interactive branch selection (`g sw`, `g amend`).

## Conventions

- Install scripts use `set -e` for fail-fast behavior
- New shell helpers go in `scripts/` as `<name>.sh` files (auto-sourced)
- Platform differences are handled by separate install scripts, not conditionals
