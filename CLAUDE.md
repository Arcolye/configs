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
- **`install_mac.sh` / `install_apt.sh`** — Platform-specific installers (Homebrew on mac, apt on Debian); both call `link_dotfiles.sh`
- **`karabiner.json`** — macOS keyboard remapping (caps→ctrl/esc, command tap overrides)
- **`omarchy/`** — Omarchy customizations, applied by `omarchy/install.sh` (called from `install_omarchy.sh`, safe to re-run): hypridle-based monitor-off with no screensaver or auto-lock, the `sahv.monitor` Display panel clone with an "Auto Monitor Off" slider and click-to-toggle display rows (`bin/omarchy-monitor-toggle`, which remembers disabled monitors across reboots via a loader copied into `~/.local/state/omarchy/toggles/hypr/` and runs a `--watch` hotplug listener from `autostart.lua` that re-enables everything if all connected monitors end up disabled), `hypr/looknfeel.lua`, a minimal `starship.toml`, bar tweaks (12-hour clock, Tailscale widget), and Steam games in the app launcher (`bin/steam-desktop-sync` writes `~/.local/share/applications/steam-game-<appid>.desktop` per installed game, launching via `steam://rungameid/`; the `systemd/steam-desktop-sync.path` user unit, copied into `~/.config/systemd/user/`, re-runs it when `~/.local/share/Steam/steamapps` changes). Files Omarchy only overwrites on a manual `omarchy refresh` (`bin/`, `plugins/`, `hypr/looknfeel.lua`, `starship.toml`) are symlinked into place. Files Omarchy rewrites itself (`~/.config/omarchy/shell.json`, `~/.config/hypr/hyprland.lua`, `autostart.lua`) are edited in place by the installer and must never be symlinked, since Omarchy migrations replace them via tmp+mv. The plugin symlink disables hot-reload, so run `omarchy restart shell` after editing it.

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
