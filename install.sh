#!/usr/bin/env bash
# install.sh — install claude-switch and its shim commands
#
# Symlinks the three scripts into ~/.local/bin/ and bootstraps the presets
# directory at ~/.claude-switcher/presets/. Idempotent: safe to re-run.

set -euo pipefail

# Sensitive files (presets can contain API tokens) — keep everything we
# create at 600 / 700 or tighter.
umask 077

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${CLAUDE_SWITCH_BIN_DIR:-$HOME/.local/bin}"
PRESET_DIR="$HOME/.claude-switcher/presets"

SCRIPTS=(claude-switch claude-anthropic claude-minimax)

echo "Installing claude-switch from: $SCRIPT_DIR"
echo "Linking scripts into:         $BIN_DIR"
echo

# Ensure ~/.local/bin exists
if [[ ! -d "$BIN_DIR" ]]; then
  echo "Creating $BIN_DIR"
  mkdir -p "$BIN_DIR"
fi

# Warn if BIN_DIR doesn't appear to be on PATH
if ! command -v claude-switch >/dev/null 2>&1; then
  if [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
    echo "warning: $BIN_DIR is not on your PATH."
    echo "         Add this to your ~/.bashrc or ~/.zshrc:"
    echo "           export PATH=\"\$HOME/.local/bin:\$PATH\""
    echo
  fi
fi

# Symlink each script. If a real file already exists at the target, back it
# up first instead of clobbering.
for s in "${SCRIPTS[@]}"; do
  src="$SCRIPT_DIR/$s"
  dst="$BIN_DIR/$s"
  if [[ ! -f "$src" ]]; then
    echo "error: missing source script: $src" >&2
    exit 1
  fi
  if [[ -e "$dst" && ! -L "$dst" ]]; then
    mv "$dst" "${dst}.bak.$(date +%Y%m%d-%H%M%S)"
    echo "Backed up existing $dst"
  fi
  ln -sf "$src" "$dst"
  echo "Linked $dst -> $src"
done

# Bootstrap presets dir
mkdir -p "$PRESET_DIR"
# Always tighten perms, even if the dir already existed
chmod 700 "$PRESET_DIR"
if [[ ! -f "$PRESET_DIR/anthropic.json" ]]; then
  printf '{}\n' > "$PRESET_DIR/anthropic.json"
  echo "Created $PRESET_DIR/anthropic.json (empty env)"
fi
chmod 600 "$PRESET_DIR/anthropic.json"
# Tighten perms on any other preset files already present (e.g. minimax.json
# carried over from a previous install or a manual setup)
find "$PRESET_DIR" -maxdepth 1 -type f -name '*.json' -exec chmod 600 {} + 2>/dev/null || true

# Also tighten perms on the live settings.json — it can contain the API token
if [[ -f "$HOME/.claude/settings.json" ]]; then
  chmod 600 "$HOME/.claude/settings.json"
  echo "Locked down $HOME/.claude/settings.json to 600"
fi
# And on any pre-existing backups
if [[ -d "$HOME/.claude/backups" ]]; then
  chmod 700 "$HOME/.claude/backups"
  find "$HOME/.claude/backups" -maxdepth 1 -type f -name 'settings.*.json' -exec chmod 600 {} + 2>/dev/null || true
  echo "Locked down $HOME/.claude/backups/ (700) and contents (600)"
fi

echo
echo "Done."
echo
echo "Quick start:"
echo "  claude-switch status            # show current provider"
echo "  claude-switch anthropic         # switch to Anthropic Claude"
echo "  claude-switch minimax           # switch to MiniMax M3"
echo "  claude                          # launch Claude Code"
echo
echo "If you're switching to Anthropic for the first time, run \`claude login\`"
echo "to authenticate with your Claude subscription before launching."
