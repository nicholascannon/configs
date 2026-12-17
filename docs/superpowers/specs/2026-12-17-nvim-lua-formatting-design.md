# Lua Formatting & Lua Tooling Design

> Status: approved (options chosen by user 2026-12-17: tabs, mason, smoke gate).
> Deferred from the §2 structure refactor (issue #3, comment 2026-12-17T02:18:49Z).

## Goal

Give the nvim config the same Lua tooling every other language in it already
has: a formatter (`stylua`), an LSP (`lua_ls`), a committed style config, and a
repo-wide formatting normalization pass — as a standalone PR so formatting
diffs don't mix with structural moves.

## Decisions

- **Indentation: tabs.** stylua's default; 22 of 26 tracked Lua files already
  use tabs, so the normalization diff is limited to the theme files and
  `splash_quotes.lua`.
- **Tool source: mason.** `stylua` joins the existing mason-registry install
  loop in `lua/plugins/lsp.lua` (alongside `prettier`, `biome`, `shellcheck`,
  `shfmt`); `lua_ls` joins `mason-lspconfig`'s `ensure_installed`. No brew
  entry; fresh machines get both automatically.
- **Smoke gate: yes.** `scripts/nvim-smoke.sh` runs `stylua --check` over the
  nvim config when stylua is on PATH (soft dependency; mason puts it on PATH
  inside nvim, brew users get it too). Pre-commit already runs the smoke script
  when `packages/nvim/` changes, so formatting is enforced there.

## Changes

1. **`.stylua.toml`** at `packages/nvim/.config/nvim/`:
   `indent_type = "Tabs"`, `column_width = 100`, `quote_style = "AutoPreferDouble"`.
2. **`lua/plugins/conform.lua`**: `lua = { "stylua" }` in `formatters_by_ft`.
3. **`lua/plugins/lsp.lua`**: `stylua` in the mason-registry install list;
   `lua_ls` in `ensure_installed` with minimal settings — workspace library
   pointing at `$VIMRUNTIME/lua` and `${3rd}/luv/library` so `vim.*` and
   async APIs resolve without lazydev.nvim (that remains a §3 decision).
4. **Reformat pass**: `stylua` over all tracked Lua files under
   `packages/nvim/.config/nvim/` (mostly converts `lua/themes/aero/*` and
   `lua/splash_quotes.lua` to tabs).
5. **`scripts/nvim-smoke.sh`**: stylua check gate as above.

## Explicitly out of scope

- `lazydev.nvim` (§3 addition).
- Any behavioral/keymap/plugin changes — formatting only.
- `local.lua` (gitignored, untracked).

## Verification

- `./scripts/nvim-smoke.sh` green after each commit.
- `stylua --check` clean across the config.
- Restow `nvim` after adding `.stylua.toml`; smoke test still boots via the
  stowed symlinks.

## Commits

- `chore(nvim): add stylua config and lua_ls` — items 1–3 + 5.
- `style(nvim): normalize Lua formatting via stylua` — item 4.
