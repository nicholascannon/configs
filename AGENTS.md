# AGENTS.md

This file provides guidance to AI coding agents when working with code in this repository.

## What This Is

Personal dotfiles managed with [GNU Stow](https://www.gnu.org/software/stow/). Each directory under `packages/` is a stow package that symlinks into `$HOME` (or a specific target). No build system or CI. The only test is the nvim smoke test, which the pre-commit hook runs when a commit touches `packages/nvim/`.

## Commands

```sh
# Install everything: brew formulae/casks, git-cloned deps (p10k, lazy.nvim,
# zsh plugins), stows packages, links ghostty and installs missing VS Code
# extensions. Idempotent; safe to re-run.
./install.sh

# Stow a single package manually
stow --no-folding --dir=packages --target="$HOME" --restow <package>

# Check the nvim config boots without errors (installs missing plugins)
./scripts/nvim-smoke.sh

# Ghostty config lives outside $HOME, symlinked separately
ln -sf $(pwd)/packages/ghostty/config "$HOME/Library/Application Support/com.mitchellh.ghostty/config"
```

## Stow Packages

| Package   | Target                  | What it configures                                            |
| --------- | ----------------------- | ------------------------------------------------------------- |
| `agents`  | `~/.agents/skills/`      | Shared hand-written skills for Codex, Claude Code and Pi |
| `claude`  | `~/.claude/`            | Claude Code settings, global CLAUDE.md, statusline, output styles, skills |
| `codex`   | `~/.codex/`             | Codex preferences, global instructions and plugin marketplaces |
| `git`     | `~/.config/git/`        | Shared git settings + global ignore (identity/signing stay in untracked `~/.gitconfig`) |
| `gnupg`   | `~/.gnupg/`             | gpg-agent.conf (pinentry-mac, long passphrase cache)          |
| `nvim`    | `~/.config/nvim/`       | Neovim (native LSP, Treesitter, lazy.nvim)                    |
| `vscode`  | `~/.vscode/extensions/`, `~/Library/.../Code/` | VS Code settings + keybindings, and the Aero color theme as an unpacked local extension (no marketplace) |
| `zed`     | `~/.config/zed/`        | Zed editor (settings + keymap)                                |
| `zsh`     | `~/`                    | .zshrc (oh-my-zsh + p10k + fnm)                               |
| `p10k`    | `~/`                    | Powerlevel10k prompt config                                   |
| `pi`      | `~/.pi/`, `~/.pi-lens/` | Pi agent settings/themes/MCP + pi-lens config                 |
| `rex`     | `~/.config/rex/`        | Rex `init.lua` (keybindings; app preferences live in macOS defaults, untracked) |
| `ghostty` | (manual symlink)        | Ghostty terminal theme                                        |

**Codex configuration:** Edit `packages/codex/.codex/config.base.toml` and run `./install.sh`. The installer merges shared keys into the local `~/.codex/config.toml` with tomlkit. Keep the live config, credentials, plugin paths, model selection and trust decisions outside the repo. Codex's global `AGENTS.md` links to Claude's `CLAUDE.md`. Declare Git marketplaces and plugins in the template. The installer runs `codex plugin marketplace upgrade` to install or refresh Superpowers, AWS Core and Context7. The plugins provide the AWS and Context7 MCP servers.

**Pi configuration:** Edit `settings.base.json` or `mcp.base.json` under `packages/pi/.pi/agent/`, then run `./install.sh`. Stow links only the templates. The installer merges shared settings into `~/.pi/agent/settings.json`, preserving local state, and regenerates `~/.pi/agent/mcp.json`. Edit the templates, not the live files. Never stow or commit the live files or `~/.pi/agent/mcp-auth.json`. `defaultModel`/`defaultProvider` are deliberately not in the template — they are machine-local in the live settings (set with `/model` then `Ctrl+S`), so one template serves machines on different providers. Subagents inherit the parent model; the parent picks `provider/model:level` per dispatch from the provider's scoped `enabledModels`, so the template carries no per-role model pins.

**Pi agent skills:** Pi gets superpowers from the `git:github.com/obra/superpowers` package in the shared settings. The Aero Pi theme (`packages/pi/.pi/agent/themes/aero.json`) mirrors the nvim Aero palette by hand; there is no shared palette source of truth between them (same situation as the Zed/nvim pair).

## Architecture Notes

**Neovim config structure (`packages/nvim/.config/nvim/`):**

- `init.lua` — bootstrap only, plus inline one-liner plugins (e.g. `vim-sleuth`). Anything with real config gets its own file in `lua/plugins/`.
- `lua/plugins/` — one file per plugin (tiny related pairs like `gitsigns` + `vim-fugitive` share `git.lua`; tightly coupled pairs like `copilot.lua` + `CopilotChat` share `copilot.lua`). Put the plugin description comment at the top of single-plugin files.
- `lua/config/` — editor configuration only (`options.lua`, `keymaps.lua`).
- `lua/lib/` — shared helper modules (`git.lua`, `spinner.lua`). Feature modules (`splash.lua`, `tree_drag.lua`) stay directly under `lua/`.
- `lua/themes/aero/` — owns the full Aero theme (`init.lua`, `palette.lua`, `lualine.lua`); `colors/aero.lua` is a 1-line `:colorscheme` shim.
- Put every `nvim_create_autocmd` in a named `augroup`, and restow `nvim` (`stow --no-folding --dir=packages --target="$HOME" --restow nvim`) whenever adding or removing files.

**Scripts:** `scripts/` holds standalone helpers that `install.sh` does not call. `bake-bust.py <model.glb> [out.bin]` bakes the mesh the nvim splash rasterizes (stdlib only).

**Stow symlink drift:** external tools (e.g. aicodemetricsd rewriting `~/.claude/settings.json`) atomically replace symlinks with real files, which makes stow fail. `install.sh` runs `remove_drifted_targets` before restowing: for every file or symlink under `packages/<pkg>/`, it deletes whatever sits at the matching `$HOME` path unless it is the repo file. The drift pass only checks matching paths; separate installer steps deliberately update Codex’s live config and Pi’s live settings and MCP files.

**No folding:** `install.sh` stows with `--no-folding`, so stow always creates real directories and links individual files. Without it, a missing target dir (e.g. `~/.pi-lens`) would be folded into a symlink to the repo, and the tool's runtime logs and caches would land in the repo.

**Global instructions:** `packages/pi/.pi/agent/AGENTS.md` is a separately maintained superset of the Claude instructions. When editing either file, decide which changes apply to both and make those changes in both files in the same patch. Keep Pi-specific guidance in Pi only. During review, check that shared rules still agree.

**Shared skills:** Keep hand-written skills in `packages/agents/.agents/skills/`. Codex and Pi discover them directly. Add relative symlinks for each skill file under `packages/claude/.claude/skills/<name>/`. Keep Claude’s `skills/synced/` gitignored and machine-local. Never commit synced work skills or expose the whole Claude skills directory to Pi or Codex.

**Claude plugins:** `settings.json` enables `aws-core`, whose MCP server launches via `uvx`, so `uv` is in `BREW_PACKAGES`. If it fails to connect, check `uv` first. It also enables `superpowers` from `obra/superpowers-marketplace`, registered in `extraKnownMarketplaces`; on a fresh machine, run `/plugin install superpowers@superpowers-marketplace` once.

**Claude output style:** `outputStyle` is `Concise`. The `simplified-technical-english` style is kept but inactive. `/config` writes `outputStyle` to `.claude/settings.local.json`, which overrides the stowed setting; delete the key there if the style silently reverts.

**Notifications:** Claude Code's built-in `preferredNotifChannel` (auto → Ghostty) handles them; the only global hook is Rex's `SessionStart` hook. Formatting hooks are per-repo, since tooling differs between repos.

**VS Code package path:** `packages/vscode/` mirrors `~/Library/Application Support/Code/User/`, so stow descends into the existing app dir and links only `settings.json` and `keybindings.json` — `History/`, `globalStorage/`, and `workspaceStorage/` stay untracked.

**Git identity and signing:** the repo is public, so `user.name`, `user.email`, `user.signingkey` and `commit.gpgsign` live in untracked `~/.gitconfig`, which git reads after the stowed `~/.config/git/config`. Always write it with `git config --file ~/.gitconfig`: `--global` writes into the stowed repo file when `~/.gitconfig` does not exist. `install.sh` creates `~/.gnupg` as 0700 before stowing because gpg rejects looser permissions.

**Per-machine overrides:** Machine-specific config that shouldn't be committed:

- `packages/nvim/.config/nvim/local.lua` — gitignored; sourced at the top of `init.lua` for per-machine overrides (absent file is a no-op)
- `~/.zshrc.local` — sourced at end of .zshrc for machine-local env/aliases
- MCP servers in `~/.claude.json` — registered per-machine via `claude mcp add`.
  `~/.claude.json` is runtime state (caches, counters, oauth, absolute paths) and
  is deliberately not stowed, so servers must be re-added on a fresh machine.
  Expected user-scope servers: `context7`
  (`claude mcp add --transport http --scope user context7 https://mcp.context7.com/mcp --header "CONTEXT7_API_KEY: <key>"`;
  key from the password manager, never committed). Verify with `claude mcp get context7`.
  CC stores the context7 key as a plaintext header inside untracked `~/.claude.json`; never copy
  that literal into a tracked file.

**Pi MCP secrets:** Keep credentials out of tracked config. Use `${VAR}`
for runtime environment variables and `!command` where a CLI supplies credentials
(e.g. Pi’s GitHub MCP uses `gh auth token`). Slack’s client ID is the install-time
exception because Pi doesn’t expand that field; the client secret stays a runtime
placeholder. See [machine-local setup](README.md#4-add-machine-local-config) for
Slack and Linear sign-in.

**Zed personal/work toggle:** `packages/zed/.config/zed/settings.json` has commented-out blocks for work machine (copilot_chat provider) vs personal machine (openrouter provider). Swap by uncommenting the relevant block.

**Zed formatter strategy:** Default uses Biome for JS/TS/JSON. For eslint projects, a commented-out block shows the per-project `.zed/settings.json` override pattern (empty formatter array + eslint fixAll code action).
