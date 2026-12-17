# Neovim config structure refactor design

**Goal:** split the 1,301-line `packages/nvim/.config/nvim/init.lua` into domain-grouped modules and remove cross-cutting duplication (issue #3 §2) so the remaining §1 runtime fixes land as small, easy-to-review diffs.

## Approaches

- **Domain-grouped `config/` + `plugins/` modules via `lazy.nvim` `{ import = "plugins" }` (chosen):** ~6 plugin modules (`treesitter`, `lsp`, `completion`, `git`, `navigation`, `ui`) plus 3 core modules (`options`, `keymaps`, `git`) and `aero/palette.lua`. Keeps related code together without scattering into 20 tiny one-plugin files.
- **One file per plugin (`lua/plugins/<plugin>.lua`):** ~20 small files, harder to see cross-plugin seams like conform + ESLint or CodeDiff + mini.map.
- **Keep `init.lua` monolithic, only extract helpers:** doesn't solve the 1,300-line navigation and diff-review problem.

## Goals & non-goals

- **Goals:** single obvious file per subsystem; single source of truth for Aero palette and git default-branch detection; named `augroup`s for all autocmds; safe §2 hygiene fixes that don't alter UX.
- **Non-goals:** §1 runtime performance fixes (follow-up PR); §3 plugin swaps/additions; `.stylua.toml` / `lua_ls` / `stylua` formatting pass (separate standalone PR so formatting diffs don't mix with structural moves); changing `<C-j>`/`<C-k>` insert-mode behavior; renaming `echasnovski/mini.map` (avoids lockfile churn).

## Layout

```text
packages/nvim/.config/nvim/
├── init.lua                     # ~35 lines: leader, local.lua, config.*, lazy bootstrap, colorscheme, lazy.setup({ { import = "plugins" } }), splash
├── colors/aero.lua              # requires aero.palette; owns all highlights including MiniMap*
└── lua/
    ├── aero/palette.lua         # single source of truth for Aero hex palette
    ├── lualine/themes/aero.lua  # requires aero.palette
    ├── config/
    │   ├── options.lua          # editor opts, checktime, folding (M.foldtext replaces _G.FoldText)
    │   ├── keymaps.lua          # editing, window, tab reopen, yank ref, mouse toggle/wheel
    │   └── git.lua              # shared default_branch() + async branch_stat()
    ├── plugins/
    │   ├── treesitter.lua       # nvim-treesitter (+ "go" parser), nvim-treesitter-context
    │   ├── lsp.lua              # conform.nvim (biome require_cwd), mason, mason-lspconfig, LspAttach + ESLint, diagnostics
    │   ├── completion.lua       # blink.cmp, copilot.lua, CopilotChat + :GenCommit + spinner
    │   ├── git.lua              # gitsigns, vim-fugitive, codediff (WinEnter fix, binary patch w/ data guard, tree hiding, mini.map spec extension)
    │   ├── navigation.lua       # nvim-tree (+ tree_drag, width persist), telescope (+ image preview)
    │   └── ui.lua               # markview, image (+ webp patch), lualine, mini.map, vim-sleuth
    ├── splash.lua               # untouched
    ├── splash_quotes.lua        # untouched
    └── tree_drag.lua            # untouched
```

## Hygiene included

- Named `augroup` (`clear = true`, except `lsp-document-highlight` which uses `clear = false` + per-buffer clear) on every `nvim_create_autocmd`.
- Replace `_G.FoldText` with `v:lua.require('config.options').foldtext()`.
- Add `"go"` to `nvim-treesitter` `install({...})`.
- Replace hand-rolled `biome` condition in `conform.nvim` with `biome = { require_cwd = true }`.
- Guard `if data then` in CodeDiff's `inputs.read` monkey-patch.
- Use `vim.notify` instead of `print` in `toggle_mouse`.
- Use `vim.system` instead of `vim.fn.system` in `config.git.default_branch()`.

## Constraints & verification

- `install.sh` stows with `--no-folding`, so after adding new files under `packages/nvim/`, run `stow --no-folding --dir=packages --target="$HOME" --restow nvim`.
- Preserve all startup deferrals and `disabled_plugins` from `2026-12-16-nvim-startup-defer-design.md`.
- Verify with `./scripts/nvim-smoke.sh` and headless checks of loaded/deferred plugins, highlights, and keymaps.
