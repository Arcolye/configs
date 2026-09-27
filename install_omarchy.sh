#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASHRC="$HOME/.bashrc"
SOURCE_BLOCK="# BEGIN personal shell scripts
PERSONAL_SCRIPTS_DIR=\"$SCRIPT_DIR/scripts\"
for script in \"\$PERSONAL_SCRIPTS_DIR\"/*.sh; do
  [ -f \"\$script\" ] && source \"\$script\"
done
unset PERSONAL_SCRIPTS_DIR script
# END personal shell scripts"

echo "Setting up Omarchy environment..."

# Keep Omarchy's Bash configuration and add only the personal helper scripts.
touch "$BASHRC"

# Remove the loader written by the initial version of this installer.
if grep -Fqx '# Source personal shell scripts' "$BASHRC"; then
  sed -i '/^# Source personal shell scripts$/{N;d;}' "$BASHRC"
fi

if ! grep -Fqx '# BEGIN personal shell scripts' "$BASHRC"; then
  printf '\n%s\n' "$SOURCE_BLOCK" >> "$BASHRC"
fi

ln -sfn "$SCRIPT_DIR/dotfiles/gitconfig" "$HOME/.gitconfig"

"$SCRIPT_DIR/omarchy/install.sh"

echo "Omarchy setup complete!"
echo "Restart your terminal or run: source ~/.bashrc"
