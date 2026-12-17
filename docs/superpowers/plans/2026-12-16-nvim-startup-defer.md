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
- Ruling (user steer: "don't over complicate for a few ms"): conform.nvim stays eager — its `<leader>f` mapping move is the most invasive change for the smallest win. mason `registry.refresh()` gating dropped — custom pcall logic for an async, non-blocking refresh. Treesitter install gate kept only if A/B shows a real cost. — cost if wrong: a few ms left on the table, recoverable later.
- Ruling: treesitter install gate dropped after all — A/B measured **0.57ms** for the all-installed no-op at HEAD, below the 1ms bar. — if wrong, costs <1ms per startup, re-addable in one edit.

### Task 1: Defer eager plugins to lazy.nvim triggers

**Files:** `packages/nvim/.config/nvim/init.lua`, `docs/superpowers/plans/2026-12-16-nvim-startup-defer.md` (this file, checkboxes), and the spec doc (committed together).

- [x] Create branch `nvim-startup-perf` from `main`; commit spec + plan docs.
- [x] Hoist telescope's `doc_dirs` to a file-level local above `require("lazy").setup` (used by both its `config` and the `<leader>s` keys handler).
- [x] mason-lspconfig spec: `event = { "BufReadPre", "BufNewFile" }`.
- [x] mason.nvim spec: `cmd = "Mason"`.
- [x] blink.cmp spec: `event = { "BufReadPre", "BufNewFile", "InsertEnter" }`.
- [x] gitsigns.nvim spec: `event = { "BufReadPre", "BufNewFile" }`.
- [x] vim-sleuth: string spec → table with `event = { "BufReadPre", "BufNewFile" }`.
- [x] telescope spec: `cmd = "Telescope"`, `keys` for `<C-p>` (find_files) and `<leader>s` (live_grep with doc dirs); delete both `map()` calls from its config.
- [x] nvim-tree spec: `cmd = { "NvimTreeToggle", "NvimTreeOpen", "NvimTreeFocus", "NvimTreeFindFileToggle" }`, `keys` for `<C-n>`; delete the `<C-n>` `map()` from its config.
- [x] image.nvim spec: `cond = function() return #vim.api.nvim_list_uis() > 0 end`, `event = { "BufReadPre", "BufNewFile" }`.
- [x] Verify headless: the `image.nvim: cannot query terminal size` line is gone and all eight deferred plugins (conform stays eager — see ledger) report `lazy = true` / no `_.loaded` via `require("lazy").plugins()`.
- [x] Run `./scripts/nvim-smoke.sh` (must pass) and the 3-run startup median; record both here.
- [x] Commit: `perf(nvim): defer eager plugins to lazy.nvim triggers`.

**Result (2026-12-16):** smoke passed; headless startup median **66ms → 25.7ms** (5-run median, min 24.9 / max 27.7). Deferring mason-lspconfig also pulled mason + nvim-lspconfig + registry setup out of the eager path, which is why the win exceeds the audit's per-plugin estimates. image.nvim's headless error is gone (spec skipped via `cond`).

### Task 2: Gate treesitter install on missing parsers

**Files:** `packages/nvim/.config/nvim/init.lua`.

- [x] Measure the current `install()` call's headless cost (A/B with the call commented out) — only proceed if it is meaningfully >1ms.
- [x] ~~treesitter config: diff the wanted list against `get_installed()`~~ — skipped: measured cost is 0.57ms, below the bar.
- [x] ~~Run smoke test + 3-run median; commit~~ — no code change, nothing to verify or commit.

**Result (2026-12-16):** `install()` with all parsers present costs **0.57ms** headless — a gating wrapper would spend more complexity than the milliseconds it saves. Dropped per the user's steer; the audit's ~2.5ms for this path doesn't reproduce at HEAD.

### Task 3: Disable unused built-in plugins

**Files:** `packages/nvim/.config/nvim/init.lua`.

- [x] Add `performance = { rtp = { disabled_plugins = { "netrwPlugin", "tarPlugin", "zipPlugin", "gzip", "tutor", "tohtml" } } }` to the lazy.nvim options table.
- [x] Run smoke test + 3-run median; record here.
- [x] Commit: `perf(nvim): disable unused built-in plugins`.
- [x] Hand the GUI checklist from the spec to the user for spot-checking (image direct-open, completion/LSP on first file, format-on-save, `<C-p>`/`<C-n>`/`<leader>s`, lualine tree button, `nvim .` behaviour; fresh-machine note: installs now start at first file open, so a server finishing install after the first buffer's FileType needs a reopen to attach).

### Final review (2026-12-16, fresh-context reviewer)

**Verdict: ready to merge with fixes.** No criticals. All seven review-focus points verified statically: blink-before-LSP-init ordering, image.nvim BufReadPre reasoning, telescope keys/config ordering, no dangling references, lualine tree button via cmd trigger, mason dependency chain, built-ins list. `git diff main..fe231bd --stat` confirms `lazy-lock.json` untouched.

- **Important #1 (telescope image previewer errors because image.nvim is lazy) — pushed back with evidence:** lazy.nvim loads deferred plugins on `require`. Verified empirically headless: `require("telescope.builtin")` loads the deferred telescope (the post-Task-1 deferred-set run showed it unloaded at startup), so the previewer's `require("image")` loads image.nvim on demand in the GUI (`cond` is true there). The audit's original claim stands; no shim added.
- **Minor #2 (spec listed `NvimTreeFindFile`, code uses `NvimTreeFindFileToggle`) — fixed** in the spec.
- **Minor #3 (fresh-machine first-buffer LSP timing) — folded into the GUI checklist** above.

**Result (2026-12-16):** smoke passed; startup median **25.7ms → 24.5ms** (5-run, min 23.7 / max 29.3). `nvim <directory>` exits cleanly headless with netrwPlugin disabled, but the dir buffer now opens empty instead of being hijacked by nvim-tree (whose hijack only applies once it loads) — added to the GUI checklist.
