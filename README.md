# claude-switch

A small CLI for toggling [Claude Code](https://claude.ai/code) between two
providers by rewriting `~/.claude/settings.json`:

- **Anthropic Claude** — your Claude subscription via the official API and
  OAuth login.
- **MiniMax M3** — a third-party model routed through a custom base URL.

The switcher is intentionally minimal: it backs up the current settings,
swaps the `env` block, and preserves every other top-level key in
`settings.json` (like `skipDangerousModePermissionPrompt`).

## Why

If you use Claude Code with a custom model provider (a proxy, a self-hosted
gateway, an alternative vendor) but also have an Anthropic subscription, you
can end up editing `~/.claude/settings.json` by hand every time you want to
swap. This tool does that swap for you, with named commands and a backup
trail.

## Installation

Requirements: `bash`, `python3` (3.6+). `jq` is **not** required.

```bash
git clone https://github.com/madebybliss/claude-code-switcher.git
cd claude-code-switcher
./install.sh
```

The installer:

1. Symlinks `claude-switch`, `claude-anthropic`, and `claude-minimax` into
   `~/.local/bin/`. Override the destination with `CLAUDE_SWITCH_BIN_DIR`.
2. Bootstraps `~/.claude-switcher/presets/` and seeds
   `presets/anthropic.json` (empty env block).
3. Warns you if `~/.local/bin` isn't on your `PATH`.

If you ran Claude Code at least once on your current provider before
installing, the minimax preset is **not** auto-captured (the installer
doesn't touch `settings.json`). See [Capturing your first preset](#capturing-your-first-preset).

### Manual install

If you prefer not to use the installer, copy the three scripts anywhere on
your `PATH` and make them executable:

```bash
cp claude-switch claude-anthropic claude-minimax ~/.local/bin/
chmod +x ~/.local/bin/claude-*
```

## Usage

```bash
claude-switch status       # show which provider is currently active
claude-switch anthropic    # write the anthropic preset into settings.json
claude-switch minimax      # write the minimax preset into settings.json
claude-switch save-current [name]  # re-capture current env as a preset
claude-switch help
```

Plus the convenience shims:

```bash
claude-anthropic           # alias for: claude-switch anthropic
claude-minimax             # alias for: claude-switch minimax
```

A typical workflow:

```bash
claude-minimax             # switch config to MiniMax M3
claude                     # launch Claude Code

# ... do some work ...

claude-anthropic           # switch config to Anthropic Claude
claude                     # launch Claude Code
```

The plain `claude` command always uses whatever provider the settings file
was last switched to.

## Presets

Presets live in `~/.claude-switcher/presets/`, **outside** this repo:

```
~/.claude-switcher/
  presets/
    minimax.json          # env block for MiniMax M3 (contains your token)
    anthropic.json         # empty {} — clears the env so Claude Code uses defaults
```

Each preset is a JSON object whose keys become the `env` block in
`settings.json`. The `anthropic.json` preset is `{}` (empty object) — this
clears the env block entirely, after which Claude Code falls back to its
built-in defaults (`api.anthropic.com` + OAuth).

### Capturing your first preset

If `~/.claude-switcher/presets/minimax.json` doesn't exist yet (e.g. fresh
install on a machine that was already configured for a custom provider), the
switcher auto-captures the current `settings.json` env block the first time
you run it. If you want to force a re-capture:

```bash
# While your current config points at MiniMax:
claude-switch save-current minimax

# Or capture it under a different name:
claude-switch save-current work
```

### Editing a preset directly

You can edit `~/.claude-switcher/presets/minimax.json` by hand to update
your token or any other value. The file is just JSON. The switcher never
modifies preset files except via `save-current`.

## Preset variables reference

A preset is just a JSON object — its keys become the env vars written into
`settings.json`'s `env` block when the preset is activated. The bundled
MiniMax M3 preset looks like this (placeholder token — use your own):

`~/.claude-switcher/presets/minimax.json`:
```json
{
  "ANTHROPIC_BASE_URL": "https://api.minimax.io/anthropic",
  "ANTHROPIC_AUTH_TOKEN": "sk-cp-REPLACE_ME",
  "API_TIMEOUT_MS": "3000000",
  "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1",
  "ANTHROPIC_MODEL": "MiniMax-M3",
  "ANTHROPIC_SMALL_FAST_MODEL": "MiniMax-M3",
  "ANTHROPIC_DEFAULT_SONNET_MODEL": "MiniMax-M3",
  "ANTHROPIC_DEFAULT_OPUS_MODEL": "MiniMax-M3",
  "ANTHROPIC_DEFAULT_HAIKU_MODEL": "MiniMax-M3"
}
```

| Variable | Purpose |
| --- | --- |
| `ANTHROPIC_BASE_URL` | API endpoint Claude Code sends requests to. Points at the MiniMax gateway. |
| `ANTHROPIC_AUTH_TOKEN` | Your provider API token. **Never commit this — keep it in the preset file with mode `600`.** |
| `API_TIMEOUT_MS` | Per-request timeout in milliseconds. Set high (the gateway is slower than direct Anthropic). |
| `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` | `"1"` disables non-essential telemetry that the third-party gateway doesn't expect. |
| `ANTHROPIC_MODEL` | Model used for the main chat. |
| `ANTHROPIC_SMALL_FAST_MODEL` | Model used for background tasks (title generation, summarization, etc.). |
| `ANTHROPIC_DEFAULT_{SONNET,OPUS,HAIKU}_MODEL` | Aliases Claude Code resolves when it sees `claude-sonnet-*`, `claude-opus-*`, or `claude-haiku-*` model names. Point them all at `MiniMax-M3` since the gateway exposes a single model. |

The Anthropic preset is just `{}` — clearing the env block tells Claude
Code to use its built-in defaults (the official Anthropic endpoint) plus
your OAuth login.

## Safety

- Every switch writes a timestamped backup of `settings.json` to
  `~/.claude/backups/settings.<YYYYMMDD-HHMMSS>.json` **before** changing
  anything.
- Writes go to a temp file and are then `mv`'d into place — no
  half-written state.
- All top-level keys in `settings.json` other than `env` are preserved
  verbatim.

## File permissions

The switcher enforces restrictive permissions on every file it creates or
modifies, so a stray `umask 022` (or running from a shared environment)
can't accidentally leave your API token world-readable:

| Path                                       | Mode  | Set by                |
| ------------------------------------------ | ----- | --------------------- |
| `~/.claude/settings.json`                  | `600` | `claude-switch`       |
| `~/.claude/backups/`                       | `700` | `claude-switch`       |
| `~/.claude/backups/settings.*.json`        | `600` | `claude-switch`       |
| `~/.claude-switcher/presets/`              | `700` | `claude-switch`, `install.sh` |
| `~/.claude-switcher/presets/*.json`        | `600` | `claude-switch`, `install.sh` |

The script sets `umask 077` on entry and additionally does an explicit
`chmod 600` on each write, so the guarantees hold even if a parent
process resets the umask.

To restore an old config manually:

```bash
cp ~/.claude/backups/settings.<timestamp>.json ~/.claude/settings.json
```

## Uninstallation

```bash
# Remove the symlinks (or copied scripts)
rm ~/.local/bin/claude-switch ~/.local/bin/claude-anthropic ~/.local/bin/claude-minimax

# Optional: remove presets and backups
rm -rf ~/.claude-switcher ~/.claude/backups/settings.*.json
```

Then delete this repo if you cloned it.

## Files in this project

```
claude-switch          # main switcher script
claude-anthropic       # shim: claude-switch anthropic
claude-minimax         # shim: claude-switch minimax
install.sh             # one-shot installer
.gitignore
LICENSE                # MIT
README.md
```

## Security note

The MiniMax preset file contains a provider API token. It's stored in
`~/.claude-switcher/presets/minimax.json` with permissions enforced at
`600` by the switcher (see [File permissions](#file-permissions)). The
token is **not** in this repo and never will be — the repo contains only
the switcher logic.

If you accidentally commit a preset file, rotate the token immediately.

## License

[MIT](LICENSE) — do what you want, just keep the copyright notice.
