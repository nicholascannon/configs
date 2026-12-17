# Neovim startup deferral implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Defer eagerly-loaded nvim plugins behind lazy.nvim triggers and gate two eager-config costs, cutting bare/headless startup from ~66ms to low-40s without changing file-open behavior.

**Architecture:** Three independently verifiable groups in `packages/nvim/.config/nvim/init.lua`: (1) lazy-loading triggers + keymap moves into plugin specs, (2) mason-registry refresh and treesitter install gated on missing tools/parsers, (3) built-in plugin disabling via lazy.nvim options. Each group is smoke-tested and measured before its commit.

**Tech Stack:** Neovim 0.12.4, lazy.nvim (stable), shell for measurement.

**Spec:** [Neovim startup deferral design](../specs/2026-12-16-nvim-startup-defer-design.md)

## Global constraints

- Do not change any plugin pins/versions; `lazy-lock.json` must stay untouched (`Lazy! restore`, never sync).
- The nvim smoke test (`./scripts/nvim-smoke.sh`) must pass before every commit.
- No reformatting or reordering of code beyond the edits each task requires.
- Measurement: `nvim --headless --startuptime <log> +qa!` ×3, report the median of the `--- NVIM STARTED ---` timestamp.

## Review focus

- blink.cmp loading after LSP client init → completions/snippet capability silently missing on the first buffer opened.
- image.nvim loading after the initial buffer's `BufWinEnter` → `nvim foo.png` shows binary instead of the image.
- telescope/nvim-tree/conform keymaps moved into specs but broken (config not run, or `doc_dirs` closure lost).
- mason refresh gating too aggressive → tools stop auto-installing on a fresh machine.
- treesitter install gating wrong → parsers stop installing on a fresh machine or new parser added to the list never installs.

## Ledger

- Ruling: no git worktree — the repo is stowed into `$HOME`; verification needs the live symlink. Branch in the main checkout instead. — if wrong, only local history noise, branch is disposable.

### Task 1: Defer eager plugins to lazy.nvim triggers

**Files:** `packages/nvim/.config/nvim/init.lua`, `docs/superpowers/plans/2026-12-16-nvim-startup-defer.md` (this file, checkboxes), and the spec doc (committed together).

- [ ] Create branch `nvim-startup-perf` from `main`; commit spec + plan docs.
- [ ] Hoist telescope's `doc_dirs` to a file-level local above `require("lazy").setup` (used by both its `config` and the `<leader>s` keys handler).
- [ ] mason-lspconfig spec: `event = { "BufReadPre", "BufNewFile" }`.
- [ ] mason.nvim spec: `cmd = "Mason"`.
- [ ] blink.cmp spec: `event = { "BufReadPre", "BufNewFile", "InsertEnter" }`.
- [ ] gitsigns.nvim spec: `event = { "BufReadPre", "BufNewFile" }`.
- [ ] vim-sleuth: string spec → table with `event = { "BufReadPre", "BufNewFile" }`.
- [ ] telescope spec: `cmd = "Telescope"`, `keys` for `<C-p>` (find_files) and `<leader>s` (live_grep with doc dirs); delete both `map()` calls from its config.
- [ ] nvim-tree spec: `cmd = { "NvimTreeToggle", "NvimTreeOpen", "NvimTreeFocus", "NvimTreeFindFile" }`, `keys` for `<C-n>`; delete the `<C-n>` `map()` from its config.
- [ ] conform spec: `event = { "BufReadPre", "BufNewFile", "BufWritePre" }`, `cmd = "ConformInfo"`, `keys` for `<leader>f` (modes n+v, same format-then-eslint-fixall body); delete the `map()` from its config.
- [ ] image.nvim spec: `cond = function() return #vim.api.nvim_list_uis() > 0 end`, `event = { "BufReadPre", "BufNewFile" }`.
- [ ] Verify headless: the `image.nvim: cannot query terminal size` line is gone and all eight deferred plugins report `lazy = true` / no `_.loaded` via `require("lazy").plugins()`.
- [ ] Run `./scripts/nvim-smoke.sh` (must pass) and the 3-run startup median; record both here.
- [ ] Commit: `perf(nvim): defer eager plugins to lazy.nvim triggers`.

### Task 2: Gate mason refresh and treesitter install on missing tools

**Files:** `packages/nvim/.config/nvim/init.lua`.

- [ ] mason config: keep the headless guard; replace the unconditional `registry.refresh(...)` with a missing check over `prettier`, `biome`, `shellcheck`, `shfmt` (`pcall(registry.get_package, …)` + `is_installed()`); refresh + install only when at least one is missing; keep the `is_installing()` guard.
- [ ] treesitter config: compute the wanted-parsers diff against `require("nvim-treesitter").get_installed()` and call `install()` with only the missing ones (no call at all when the list is empty).
- [ ] Run smoke test + 3-run median; record here.
- [ ] Commit: `perf(nvim): skip mason refresh and treesitter install when up to date`.

### Task 3: Disable unused built-in plugins

**Files:** `packages/nvim/.config/nvim/init.lua`.

- [ ] Add `performance = { rtp = { disabled_plugins = { "netrwPlugin", "tarPlugin", "zipPlugin", "gzip", "tutor", "tohtml" } } }` to the lazy.nvim options table.
- [ ] Run smoke test + 3-run median; record here.
- [ ] Commit: `perf(nvim): disable unused built-in plugins`.
- [ ] Hand the GUI checklist from the spec to the user for spot-checking (image direct-open, completion/LSP on first file, format-on-save, `<C-p>`/`<C-n>`/`<leader>s`/`<leader>f`, lualine tree button).
