#!/bin/bash

# Get the directory where this script lives
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_DIR="$SCRIPT_DIR/dotfiles"
ZSHRC="$HOME/.zshrc"
BASHRC="$HOME/.bashrc"

ZSHRC_SOURCE_BLOCK="
# Load personal zsh config from configs repo
if [ -f \"$DOTFILES_DIR/zshrc\" ]; then
  source \"$DOTFILES_DIR/zshrc\"
fi"

# Create ~/.zshrc as a local entrypoint instead of linking it to the repo.
if [ -L "$ZSHRC" ]; then
  rm "$ZSHRC"
fi

touch "$ZSHRC"

if ! grep -Fq "source \"$DOTFILES_DIR/zshrc\"" "$ZSHRC"; then
  printf "%s\n" "$ZSHRC_SOURCE_BLOCK" >> "$ZSHRC"
fi

BASHRC_SOURCE_BLOCK="
# Load personal bash config from configs repo
if [ -f \"$DOTFILES_DIR/bashrc\" ]; then
  source \"$DOTFILES_DIR/bashrc\"
fi"

# Append to ~/.bashrc if it already exists (e.g. Omarchy manages its own),
# otherwise create it as a local entrypoint like ~/.zshrc.
touch "$BASHRC"

if ! grep -Fq "source \"$DOTFILES_DIR/bashrc\"" "$BASHRC"; then
  printf "%s\n" "$BASHRC_SOURCE_BLOCK" >> "$BASHRC"
fi

# Create symlinks
ln -sf "$DOTFILES_DIR/tmux.conf" ~/.tmux.conf
ln -sf "$DOTFILES_DIR/gitconfig" ~/.gitconfig
ln -sf "$DOTFILES_DIR/sahv.zsh-theme" ~/.oh-my-zsh/themes/sahv.zsh-theme

if command -v herdr >/dev/null 2>&1 || [ -d "$HOME/.config/herdr" ]; then
  mkdir -p "$HOME/.config/herdr"
  ln -sf "$DOTFILES_DIR/herdr-config.toml" "$HOME/.config/herdr/config.toml"
fi

if [ -d "/Applications/Karabiner-Elements.app" ] || [ -d "$HOME/Applications/Karabiner-Elements.app" ]; then
  mkdir -p "$HOME/.config/karabiner"
  ln -sf "$SCRIPT_DIR/karabiner.json" "$HOME/.config/karabiner/karabiner.json"
  echo "Linked Karabiner config"
fi

# Copy app configs from config/ (skips apps that aren't installed, never
# overwrites files changed outside the repo).
"$SCRIPT_DIR/install_config.sh"

echo "Dotfiles linked from $DOTFILES_DIR"
echo "~/.zshrc loads $DOTFILES_DIR/zshrc"
echo "~/.bashrc loads $DOTFILES_DIR/bashrc"
