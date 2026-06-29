# claude-switch

A small CLI for toggling [Claude Code](https://claude.ai/code) between any
number of provider presets by rewriting `~/.claude/settings.json`:

- **Anthropic Claude** — your Claude subscription via the official API and
  OAuth login.
- **Custom providers** — any number of third-party models routed through
  custom base URLs (e.g. `minimax`, `minimax-2.7`, `glm4.5`, your own
  gateway, etc.). Add as many as you like.

The switcher is intentionally minimal: it backs up the current settings,
swaps the `env` block, and preserves every other top-level key in
`settings.json` (like `skipDangerousModePermissionPrompt` or
`enabledPlugins`).

## Why

If you use Claude Code with multiple custom model providers — a proxy, a
self-hosted gateway, multiple alternative vendors, different model
versions of the same vendor — and also have an Anthropic subscription,
you can end up editing `~/.claude/settings.json` by hand every time you
want to swap. This tool gives you named commands for each provider, a
backup trail, and a list of available presets.

## How it works

```
  ~/.claude-switcher/presets/        ~/.claude/settings.json
  ┌───────────────────────┐          ┌──────────────────────────────┐
  │  anthropic.json   {}  │          │ env: { ... active config ... }│
  │  minimax.json   {...} │◀─writes─▶│ skipDangerousMode... : true  │
  │  minimax-2.7.json    │  (swap)   │ enabledPlugins: { ... }       │
  │  glm4.5.json         │          └─────────────┬────────────────┘
  │  my-gateway.json     │                        │ reads
  └───────────────────────┘                        ▼
                                          ┌──────────────────┐
                                          │     claude       │
                                          └──────────────────┘
```

A **preset** is a JSON file in `~/.claude-switcher/presets/`. Its
contents are the `env` block that should be in `settings.json` when
that provider is active.

`claude-switch <name>` does this, in order:

1. Backs up the current `settings.json` to
   `~/.claude/backups/settings.<timestamp>.json`.
2. Replaces the `env` block in `settings.json` with the contents of
   `presets/<name>.json`, leaving every other top-level key untouched.
3. Sets `chmod 600` on the new `settings.json` (in case your umask is
   loose).

`claude` then reads `settings.json` and uses whatever's in `env`. The
plain `claude` command doesn't know or care which preset is active —
it just reads the file.

### Important gotcha: `save-current` reads from `settings.json`, not your shell

`save-current <name>` captures the **`env` block of `settings.json`** as
a new preset. It does *not* read env vars from your current shell.

This means: if you tried a new provider by setting shell env vars
(`ANTHROPIC_BASE_URL=... ANTHROPIC_AUTH_TOKEN=... claude`) and never
wrote those into `settings.json`, then `save-current` will capture the
*old* config, not the new one.

To add a new provider correctly, you have two options:

- **Edit `settings.json` directly** with the new env block, then run
  `save-current`. The new values will be captured.
- **Launch `claude` once with the new env vars in the shell** and hope
  Claude Code writes them into `settings.json`, then run `save-current`.
  This depends on Claude Code's behavior, which isn't documented here,
  so editing the file directly is the more reliable option.

## Installation

Requirements: `bash`, `python3` (3.6+). `jq` is **not** required.

```bash
git clone https://github.com/madebybliss/claude-code-switcher.git
cd claude-code-switcher
./install.sh
```

The installer:

1. Installs `claude-switch`, `claude-anthropic`, and `claude-minimax` into
   `~/.local/bin/`. Override the destination with `CLAUDE_SWITCH_BIN_DIR`.
2. Bootstraps `~/.claude-switcher/presets/` and seeds
   `presets/anthropic.json` (empty env block).
3. Warns you if `~/.local/bin` isn't on your `PATH`.

If you want a shim for another provider, run `claude-switch enable <name>`
after creating its preset (see [Adding a new provider](#adding-a-new-provider)).

### Manual install

If you prefer not to use the installer, copy the scripts anywhere on your
`PATH` and make them executable:

```bash
cp claude-switch claude-anthropic claude-minimax ~/.local/bin/
chmod +x ~/.local/bin/claude-*
```

## Usage

```bash
claude-switch <name>          # switch to preset <name>
claude-switch list            # show all available presets, mark active
claude-switch status          # show current provider and env
claude-switch save-current <name>   # capture current env as a preset
claude-switch enable <name>   # create a shim: claude-<name>
claude-switch help
```

Plus the convenience shims (one per enabled provider):

```bash
claude-anthropic              # alias for: claude-switch anthropic
claude-minimax                # alias for: claude-switch minimax
claude-glm4.5                 # alias for: claude-switch glm4.5    (after `enable`)
```

A typical workflow:

```bash
claude-minimax                # switch config to MiniMax M3
claude                        # launch Claude Code

# ... do some work ...

claude-anthropic              # switch config to Anthropic Claude
claude                        # launch Claude Code
```

The plain `claude` command always uses whatever provider the settings file
was last switched to. Run `claude-switch list` to see which providers are
available and which is active.

## Presets

Presets live in `~/.claude-switcher/presets/`, **outside** this repo.
There is no fixed list — add as many as you like. The filename (minus
`.json`) is the preset name:

```
~/.claude-switcher/
  presets/
    anthropic.json      # empty {} — clears env, uses Anthropic defaults + OAuth
    minimax.json        # env block for MiniMax M3 (contains your token)
    minimax-2.7.json    # another version of MiniMax
    glm4.5.json         # GLM 4.5
    my-gateway.json     # your own self-hosted gateway
```

Each preset is a JSON object whose keys become the `env` block in
`settings.json`. The `anthropic.json` preset is `{}` (empty object) — this
clears the env block entirely, after which Claude Code falls back to its
built-in defaults (`api.anthropic.com` + OAuth).

## Adding a new provider

The workflow for adding a new provider (e.g. `glm4.5`):

1. **Edit `~/.claude/settings.json` to set the `env` block for the new
   provider.** See the [Preset variables reference](#preset-variables-reference)
   for the env var names. The most reliable approach is to edit the file
   directly with your preferred values, then run `claude` once to verify
   it works.

   > Setting env vars in your shell (`ANTHROPIC_BASE_URL=... claude`)
   > does **not** write to `settings.json`, so `save-current` (next step)
   > wouldn't see them. See the gotcha in [How it works](#how-it-works).

2. **Capture the working config as a preset** (so you can return to it
   later):
   ```bash
   claude-switch save-current glm4.5
   ```
   This reads the current `env` block from `settings.json` and writes it
   to `~/.claude-switcher/presets/glm4.5.json` with `chmod 600`.

3. **Optionally create a shim** for ergonomic switching:
   ```bash
   claude-switch enable glm4.5
   ```
   This writes `~/.local/bin/claude-glm4.5` — a tiny script that runs
   `claude-switch glm4.5`. After this, `claude-glm4.5` switches providers
   and `claude` launches.

To switch between providers at any point:

```bash
claude-switch list            # see all available presets
claude-switch glm4.5          # switch to glm4.5 (or use the shim)
claude                        # launch Claude Code
```

### Editing a preset directly

You can edit any `~/.claude-switcher/presets/<name>.json` file by hand
to update the token or any other value. The file is just JSON. The
switcher never modifies preset files except via `save-current`.

If you have a fresh install and no preset exists yet for your current
provider, see [Adding a new provider](#adding-a-new-provider) — the
`save-current` step creates the preset for you.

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
| `ANTHROPIC_BASE_URL` | API endpoint Claude Code sends requests to. Points at the provider's gateway. |
| `ANTHROPIC_AUTH_TOKEN` | Your provider API token. **Never commit this — keep it in the preset file with mode `600`.** |
| `API_TIMEOUT_MS` | Per-request timeout in milliseconds. Set high (third-party gateways are often slower than direct Anthropic). |
| `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` | `"1"` disables non-essential telemetry that third-party gateways don't expect. |
| `ANTHROPIC_MODEL` | Model used for the main chat. |
| `ANTHROPIC_SMALL_FAST_MODEL` | Model used for background tasks (title generation, summarization, etc.). |
| `ANTHROPIC_DEFAULT_{SONNET,OPUS,HAIKU}_MODEL` | Aliases Claude Code resolves when it sees `claude-sonnet-*`, `claude-opus-*`, or `claude-haiku-*` model names. Point them all at the same model since most gateways expose a single model. |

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
| `~/.local/bin/claude-*` (shims)            | `755` | `claude-switch enable` |

The script sets `umask 077` on entry and additionally does an explicit
`chmod 600` on each write, so the guarantees hold even if a parent
process resets the umask.

To restore an old config manually:

```bash
cp ~/.claude/backups/settings.<timestamp>.json ~/.claude/settings.json
```

## Troubleshooting

**`claude-switch foo` says "no preset named 'foo'".**
The preset file doesn't exist. Run `claude-switch list` to see what
names are available. If you haven't created the preset yet, see
[Adding a new provider](#adding-a-new-provider).

**`claude-foo` (a shim) is "command not found" after I ran `enable`.**
The shim lives in `~/.local/bin/` by default. Either `~/.local/bin` is
not on your `PATH`, or you set `CLAUDE_SWITCH_BIN_DIR` to somewhere
else when running install.sh. Check with `ls ~/.local/bin/claude-foo`
and `echo "$PATH"`.

**After switching to `anthropic`, `claude` fails with an auth / OAuth error.**
You haven't logged in to your Claude subscription on this machine. Run
`claude login` once (no env switching needed — it'll use the empty env
block that the anthropic preset sets).

**`claude` still uses the old provider after I switched.**
Either (a) you have `ANTHROPIC_BASE_URL` or `ANTHROPIC_AUTH_TOKEN` set
as a shell env var, which takes precedence over `settings.json`; or
(b) you have a different `claude` binary in the way. Run `claude-switch
status` to see what's in `settings.json`, then `env | grep ANTHROPIC`
to check for shell-level overrides.

**`save-current foo` captured the wrong config.**
`save-current` reads from `settings.json`, not from your current shell
env vars. See the gotcha at the top of [How it works](#how-it-works) —
you need to either edit `settings.json` directly, or launch `claude`
once with the new env vars in the shell *and* let Claude Code write
them to `settings.json` (not all versions do this; editing the file
directly is more reliable).

**"Permission denied" reading a preset file.**
The preset was created or edited with loose permissions. Run
`chmod 600 ~/.claude-switcher/presets/*.json` to fix it. The switcher
also tightens perms automatically on every run.

**I want to remove a preset.**
Just delete the file:
```bash
rm ~/.claude-switcher/presets/foo.json
```
The active config is unchanged — `claude-switch` will only switch to
`foo` if you re-create the preset.

**I want to remove a shim.**
```bash
rm ~/.local/bin/claude-foo
```
The underlying preset is unchanged — you can still switch to it via
`claude-switch foo`.

## Uninstallation

```bash
# Remove the switcher and any shims
rm ~/.local/bin/claude-switch ~/.local/bin/claude-*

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

Additional provider shims (`claude-glm4.5`, `claude-minimax-2.7`, etc.)
are created by `claude-switch enable <name>` after you add a preset.

## Security note

Preset files (e.g. `~/.claude-switcher/presets/minimax.json`) can contain
API tokens. They're stored with permissions enforced at `600` by the
switcher (see [File permissions](#file-permissions)). Tokens are **not**
in this repo and never will be — the repo contains only the switcher
logic.

If you accidentally commit a preset file, rotate the token immediately.

## License

[MIT](LICENSE) — do what you want, just keep the copyright notice.
