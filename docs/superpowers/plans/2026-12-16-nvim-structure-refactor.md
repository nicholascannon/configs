# Neovim Config Structure Refactor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Split the 1,301-line `packages/nvim/.config/nvim/init.lua` into domain-grouped `config/` and `plugins/` modules, deduplicate the Aero palette and git base-branch logic, and apply safe Lua hygiene fixes without altering UX or startup deferrals.

**Architecture:** `init.lua` becomes a ~35-line bootstrap that sets leaders, loads `local.lua`, requires `config.options` and `config.keymaps`, bootstraps `lazy.nvim`, applies `colorscheme aero`, calls `lazy.setup({ { import = "plugins" } }, ...)`, and starts `splash`. Six domain-grouped plugin files under `lua/plugins/` own their plugin specs and co-located autocmds/commands, using `lazy.nvim` spec-merging so CodeDiff's `mini.map` hooks live inside `plugins/git.lua` with zero coupling in `plugins/ui.lua`.

**Tech Stack:** Neovim 0.12+, Lua, `lazy.nvim`, GNU Stow (`--no-folding`).

**Spec:** `docs/superpowers/specs/2026-12-16-nvim-structure-refactor-design.md`

## Global Constraints

- Preserve all startup deferrals and `performance.rtp.disabled_plugins` from `docs/superpowers/specs/2026-12-16-nvim-startup-defer-design.md`.
- Do not touch `lua/splash.lua`, `lua/splash_quotes.lua`, or `lua/tree_drag.lua`.
- Do not change insert-mode `<C-j>`/`<C-k>` behavior or rename `echasnovski/mini.map`.
- Do not add `.stylua.toml`, `stylua`, or `lua_ls` (deferred to a standalone formatting PR).
- Every `nvim_create_autocmd` must belong to a named `augroup` (`clear = true`, except `lsp-document-highlight` which keeps `clear = false` + per-buffer clear).
- After creating any new file under `packages/nvim/`, run `stow --no-folding --dir=packages --target="$HOME" --restow nvim` before verifying.
- Conventional Commits with no agent attribution.

## Review Focus

- **Stow `--no-folding` symlink visibility:** New files under `packages/nvim/.config/nvim/lua/` are invisible in `~/.config/nvim/` until restowed; verify symlinks exist in `$HOME/.config/nvim/` in every task.
- **`lazy.nvim` spec-merge order for `mini.map`:** `plugins/git.lua` loads alphabetically before `plugins/ui.lua`; both must append to `opts.integrations = opts.integrations or {}` rather than overwriting it so `codediff_minimap_lines` is never dropped.
- **Startup deferral regression:** Moving specs to `lua/plugins/` must not eagerly load any deferred plugin (e.g. via a top-level `require` in `init` or a missing `event`/`cmd`/`keys`/`cond` trigger).
- **Non-git directory in `config.git.default_branch()`:** Calling `default_branch()` outside a git repo (or without `origin/*`) must return `nil` cleanly without throwing.
- **Colorscheme reload preserves `MiniMap*` highlights:** Re-running `vim.cmd.colorscheme("aero")` clears highlights first; `colors/aero.lua` must define `MiniMapNormal`, `MiniMapSymbolView`, `MiniMapSymbolLine`, and `MiniMapSymbolCount` with non-nil `fg` and `bg`.

---

### Task 1: Extract Aero palette and move `MiniMap*` highlights into `colors/aero.lua`

**Files:**
- Create: `packages/nvim/.config/nvim/lua/aero/palette.lua`
- Modify: `packages/nvim/.config/nvim/colors/aero.lua`
- Modify: `packages/nvim/.config/nvim/lua/lualine/themes/aero.lua`
- Modify: `packages/nvim/.config/nvim/init.lua`

**Interfaces:**
- Produces: `require("aero.palette")` returning the table of Aero hex color strings (`bg`, `bg_dark`, `bg_elevated`, `bg_float`, `bg_active_line`, `fg`, `fg_muted`, `fg_disabled`, `border`, `border_focused`, `line_nr`, `line_nr_active`, `accent`, `comment`, `comment_doc`, `string`, `constant`, `keyword`, `func`, `variable_special`, `parameter`, `operator`, `punctuation`, `tag`, `attribute`, `error`, `warning`, `info`, `hint`, `created`, `deleted`, `modified`, `selection`, `search`).

- [ ] **Step 1: Create `packages/nvim/.config/nvim/lua/aero/palette.lua`**

Move the `c = { ... }` table verbatim from `packages/nvim/.config/nvim/colors/aero.lua` (lines 12–49) into `lua/aero/palette.lua` and `return` it. Keep its comments intact.

- [ ] **Step 2: Update `packages/nvim/.config/nvim/colors/aero.lua`**

Replace the inline `local c = { ... }` table with `local c = require("aero.palette")`. Add the four `MiniMap*` highlight groups (matching the colors `style_minimap` previously derived from `LineNr`/`Comment`/`Function`/`Normal`):

```lua
-- mini.map
hl(0, "MiniMapNormal", { fg = c.line_nr, bg = c.bg })
hl(0, "MiniMapSymbolView", { fg = c.comment, bg = c.bg })
hl(0, "MiniMapSymbolLine", { fg = c.func, bg = c.bg })
hl(0, "MiniMapSymbolCount", { fg = c.comment, bg = c.bg })
```

- [ ] **Step 3: Update `packages/nvim/.config/nvim/lua/lualine/themes/aero.lua`**

Replace the copied `local c = { ... }` table with `local c = require("aero.palette")`. Map modes to the exact same hex values via palette keys: `normal = mode(c.fg)`, `insert = mode(c.string)`, `visual = mode(c.keyword)`, `replace = mode(c.constant)`, `command = mode(c.accent)`, `terminal = command`, and update the top comment to reflect the shared palette.

- [ ] **Step 4: Remove `style_minimap()` from `packages/nvim/.config/nvim/init.lua`**

In the `echasnovski/mini.map` spec's `config` function in `init.lua`, remove `style_minimap`, its call, and its `ColorScheme` autocmd (keeping `minimap.setup(...)` and `minimap.open()`).

- [ ] **Step 5: Restow and verify**

Run:
```bash
stow --no-folding --dir=packages --target="$HOME" --restow nvim
test -L "$HOME/.config/nvim/lua/aero/palette.lua"
./scripts/nvim-smoke.sh
nvim --headless -c 'lua
  vim.cmd.colorscheme("aero")
  for _, g in ipairs({ "MiniMapNormal", "MiniMapSymbolView", "MiniMapSymbolLine", "MiniMapSymbolCount" }) do
    local hl = vim.api.nvim_get_hl(0, { name = g, link = false })
    assert(hl.fg and hl.bg, g .. " missing fg/bg")
  end
  local t = require("lualine.themes.aero")
  assert(t.normal.a.bg == "#e2e2e2" and t.insert.a.bg == "#5cc191" and t.visual.a.bg == "#b483e8")
  assert(t.replace.a.bg == "#e0ab4f" and t.command.a.bg == "#3898e0")
  print("OK")
' +qa
```
Expected: `nvim smoke test passed` and `OK` with exit 0.

- [ ] **Step 6: Commit**

```bash
git add packages/nvim/.config/nvim/lua/aero/palette.lua packages/nvim/.config/nvim/colors/aero.lua packages/nvim/.config/nvim/lua/lualine/themes/aero.lua packages/nvim/.config/nvim/init.lua
git commit -m "refactor(nvim): extract shared aero palette and move MiniMap highlights"
```

---

### Task 2: Extract core config modules (`config.options`, `config.keymaps`, `config.git`)

**Files:**
- Create: `packages/nvim/.config/nvim/lua/config/options.lua`
- Create: `packages/nvim/.config/nvim/lua/config/keymaps.lua`
- Create: `packages/nvim/.config/nvim/lua/config/git.lua`
- Modify: `packages/nvim/.config/nvim/init.lua`

**Interfaces:**
- Produces `config.options`:
  - Side effect on `require`: sets editor options, `mousescroll = "ver:1,hor:1"`, `checktime` autocmd in augroup `config-checktime`, and folding options with `opt.foldtext = "v:lua.require('config.options').foldtext()"`.
  - `M.foldtext() -> table` (same chunk-list behavior as previous `_G.FoldText`).
- Produces `config.keymaps`:
  - Side effect on `require`: registers editing/window/tab/yank/mouse keymaps and `tab_snapshot` autocmds in augroup `config-tab-reopen`.
- Produces `config.git`:
  - `M.default_branch() -> string|nil` — synchronous via `vim.system`, resolves `origin/HEAD` → `origin/main` → `origin/master`, strips `origin/`, notifies error and returns `nil` if none resolves.
  - `M.branch_stat(cwd: string, on_result: fun(stat: { files: string, added: string, removed: string }))` — asynchronous via `vim.system({ "sh", "-c", ... }, { cwd = cwd, text = true }, ...)` using the same `origin/HEAD` → `origin/main` → `origin/master` fallback, invoking `on_result(stat)` on `vim.schedule`.

- [ ] **Step 1: Create `packages/nvim/.config/nvim/lua/config/options.lua`**

Move the editor settings (`opt.termguicolors` through `opt.titlestring`, plus `opt.mousescroll = "ver:1,hor:1"`), the `checktime` autocmd (with `group = vim.api.nvim_create_augroup("config-checktime", { clear = true })`), and the folding section from `init.lua`. Leave the `WinEnter` line-number workaround in `init.lua` for Task 3 (`plugins/git.lua`). Replace `function _G.FoldText()` with `M.foldtext()` and set `opt.foldtext = "v:lua.require('config.options').foldtext()"`. Return `M`.

- [ ] **Step 2: Create `packages/nvim/.config/nvim/lua/config/keymaps.lua`**

Move the editing keymaps, `<leader>pr`, terminal `<Esc><Esc>`, tab snapshot/reopen (`group = vim.api.nvim_create_augroup("config-tab-reopen", { clear = true })`), `<leader>yr`, `toggle_mouse` (`mm`), and `wheel_scroll` (`<ScrollWheelUp>`/`<ScrollWheelDown>`) from `init.lua`. In `toggle_mouse`, replace `print("mouse on")` / `print("mouse off")` with `vim.notify("mouse on")` / `vim.notify("mouse off")`. Keep insert-mode `<C-j>`/`<C-k>` mappings unchanged.

- [ ] **Step 3: Create `packages/nvim/.config/nvim/lua/config/git.lua`**

Implement `M.default_branch()` using `vim.system(...):wait()` (instead of `vim.fn.system`):
1. `vim.system({ "git", "symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD" }, { text = true }):wait()` — if `code == 0`, trim and strip `^origin/`.
2. Otherwise loop `{ "main", "master" }` with `vim.system({ "git", "rev-parse", "--quiet", "--verify", "origin/" .. b }):wait()` — first `code == 0` wins.
3. If none resolves, `vim.notify("default_branch: no origin/HEAD or origin/{main,master}", vim.log.levels.ERROR)` and return `nil`.

Implement `M.branch_stat(cwd, on_result)`:
- Shell script resolves `base` with the same `origin/HEAD` → `origin/main` → `origin/master` fallback, computes `mb=$(git merge-base "$base" HEAD 2>/dev/null) || exit 0`, and runs `git diff --shortstat "$mb"`.
- Parses output into `{ files = file_icon .. " " .. files, added = "+" .. ..., removed = "-" .. ... }` (or empty strings when no files changed), then calls `vim.schedule(function() on_result(stat) end)`.
- Resolve `file_icon = vim.fn.nr2char(0xf15b)` at module load time (not inside the async callback).

- [ ] **Step 4: Wire `init.lua` to `config.options`, `config.keymaps`, and `config.git`**

In `packages/nvim/.config/nvim/init.lua`:
- Replace the extracted sections with `require("config.options")` and `require("config.keymaps")`.
- Replace `default_branch()` calls in `codediff_vs_base` with `require("config.git").default_branch()`.
- In lualine's `config`, replace `stat_script`/`parse_stat`/`vim.system` inside `refresh_branch_stat` with a call to `require("config.git").branch_stat(vim.fn.getcwd(), function(stat) ... end)` (keeping the `stat_running` + 2000ms throttle in lualine).

- [ ] **Step 5: Restow and verify**

Run:
```bash
stow --no-folding --dir=packages --target="$HOME" --restow nvim
for f in options keymaps git; do test -L "$HOME/.config/nvim/lua/config/$f.lua"; done
./scripts/nvim-smoke.sh
nvim --headless -c 'lua
  assert(_G.FoldText == nil, "_G.FoldText should be removed")
  assert(type(require("config.options").foldtext) == "function")
  assert(vim.o.foldtext == "v:lua.require(\x27config.options\x27).foldtext()")
  assert(require("config.git").default_branch() == "main")
  vim.cmd.cd("/tmp")
  assert(require("config.git").default_branch() == nil)
  print("OK")
' +qa
```
Expected: `nvim smoke test passed` and `OK` with exit 0.

- [ ] **Step 6: Commit**

```bash
git add packages/nvim/.config/nvim/lua/config/ packages/nvim/.config/nvim/init.lua
git commit -m "refactor(nvim): extract config options, keymaps, and shared git helpers"
```

---

### Task 3: Split plugin specs into `lua/plugins/` and slim down `init.lua`

**Files:**
- Create: `packages/nvim/.config/nvim/lua/plugins/treesitter.lua`
- Create: `packages/nvim/.config/nvim/lua/plugins/lsp.lua`
- Create: `packages/nvim/.config/nvim/lua/plugins/completion.lua`
- Create: `packages/nvim/.config/nvim/lua/plugins/git.lua`
- Create: `packages/nvim/.config/nvim/lua/plugins/navigation.lua`
- Create: `packages/nvim/.config/nvim/lua/plugins/ui.lua`
- Modify: `packages/nvim/.config/nvim/init.lua`

**Interfaces:**
- Consumes: `config.git` (`default_branch`, `branch_stat`), `tree_drag` (`attach`).
- Produces: Six `lazy.nvim` spec modules imported via `{ import = "plugins" }`.
- Cross-file spec merge: `plugins/ui.lua` and `plugins/git.lua` both define `opts = function(_, opts)` on `"echasnovski/mini.map"` and append to `opts.integrations = opts.integrations or {}`.

- [ ] **Step 1: Create `packages/nvim/.config/nvim/lua/plugins/treesitter.lua`**

Move `nvim-treesitter/nvim-treesitter` and `nvim-treesitter/nvim-treesitter-context` from `init.lua`. Add `"go"` to the `install({...})` list. Attach `group = vim.api.nvim_create_augroup("treesitter-start", { clear = true })` to the `FileType` autocmd.

- [ ] **Step 2: Create `packages/nvim/.config/nvim/lua/plugins/lsp.lua`**

Move `stevearc/conform.nvim`, `mason-org/mason.nvim`, and `mason-org/mason-lspconfig.nvim` from `init.lua`:
- In `conform.nvim`: stay eager (no `event`/`cmd`); replace `formatters.biome.condition` with `biome = { require_cwd = true }`; keep `<leader>f` mapping in `config`.
- In `mason-lspconfig.nvim`: keep `event = { "BufReadPre", "BufNewFile" }`; add an `init` function that registers:
  - `LspAttach` autocmd in `group = vim.api.nvim_create_augroup("lsp-attach", { clear = true })` (keeping `lsp-document-highlight` with `clear = false` + per-buffer clear, and ESLint `BufWritePre` inside `LspAttach`).
  - `[g`, `]g`, `<Esc>` hover-float-close keymaps.
  - `vim.diagnostic.config({ virtual_text = true, float = { border = "solid" } })`.

- [ ] **Step 3: Create `packages/nvim/.config/nvim/lua/plugins/completion.lua`**

Move `saghen/blink.cmp`, `zbirenbaum/copilot.lua`, and `CopilotC-Nvim/CopilotChat.nvim` from `init.lua`, along with `start_spinner` and `copilot_commit` as file-local helpers. Register `:GenCommit` in `CopilotChat.nvim`'s `init` function (so `:GenCommit` is available before `CopilotChat` loads, matching current behavior).

- [ ] **Step 4: Create `packages/nvim/.config/nvim/lua/plugins/git.lua`**

Move `lewis6991/gitsigns.nvim`, `tpope/vim-fugitive`, and `esmuellert/codediff.nvim` from `init.lua`, plus all CodeDiff-related helpers:
- File-local `codediff_vs_base()` calling `require("config.git").default_branch()`.
- File-local `codediff_minimap_lines()`.
- In `codediff.nvim`:
  - `init`: registers the `WinEnter` line-number workaround in `group = vim.api.nvim_create_augroup("codediff-line-numbers", { clear = true })`.
  - `config`: binary-file `inputs.read` monkey-patch with `if data then` guard around the `for _, side` loop; `CodeDiffOpen`, `CodeDiffClose`, `WinResized`, `TabEnter` autocmds all in `group = vim.api.nvim_create_augroup("codediff", { clear = true })`.
- Companion spec entry in the returned list for `"echasnovski/mini.map"` (`optional = true`):
  - `init`: registers `CodeDiffOpen` and `CodeDiffOpen`/`CodeDiffFileSelect` refresh autocmds in `group = vim.api.nvim_create_augroup("codediff-minimap", { clear = true })`.
  - `opts = function(_, opts)`: appends `codediff_minimap_lines` to `opts.integrations = opts.integrations or {}`.

- [ ] **Step 5: Create `packages/nvim/.config/nvim/lua/plugins/navigation.lua`**

Move `nvim-tree/nvim-tree.lua` (with `WinResized` in `group = vim.api.nvim_create_augroup("nvim-tree-resize", { clear = true })`) and `nvim-telescope/telescope.nvim` (with `TelescopePrompt` in `group = vim.api.nvim_create_augroup("telescope-image-preview", { clear = true })`) from `init.lua`.

- [ ] **Step 6: Create `packages/nvim/.config/nvim/lua/plugins/ui.lua`**

Move `OXY2DEV/markview.nvim` (`group = vim.api.nvim_create_augroup("markview-markdown", { clear = true })`), `3rd/image.nvim` (with WebP `dimensions.get_dimensions` monkey-patch), `nvim-lualine/lualine.nvim` (with `group = vim.api.nvim_create_augroup("lualine", { clear = true })` for both `ColorScheme` and branch-stat refresh autocmds, calling `require("config.git").branch_stat`), `echasnovski/mini.map`, and `tpope/vim-sleuth` from `init.lua`.
- In `echasnovski/mini.map`:
  - `opts = function(_, opts)`: sets `opts.symbols`, `opts.window`, and appends `require("mini.map").gen_integration.gitsigns()` to `opts.integrations = opts.integrations or {}` (preserving anything `plugins/git.lua` added).
  - `config = function(_, opts)`: calls `require("mini.map").setup(opts)` and `require("mini.map").open()`.

- [ ] **Step 7: Replace `packages/nvim/.config/nvim/init.lua` with the slim bootstrap**

Keep only: leader globals, `pcall(dofile, local.lua)`, `require("config.options")`, `require("config.keymaps")`, `lazy.nvim` bootstrap, `vim.cmd.colorscheme("aero")`, `require("lazy").setup({ { import = "plugins" } }, { install = ..., performance = ... })`, and `require("splash").setup()`.

- [ ] **Step 8: Restow and verify**

Run:
```bash
stow --no-folding --dir=packages --target="$HOME" --restow nvim
for f in treesitter lsp completion git navigation ui; do test -L "$HOME/.config/nvim/lua/plugins/$f.lua"; done
./scripts/nvim-smoke.sh
nvim --headless -c 'lua
  local plugins = {}
  for _, p in ipairs(require("lazy").plugins()) do plugins[p.name] = p end
  local must_stay_deferred = {
    "mason.nvim", "mason-lspconfig.nvim", "nvim-lspconfig", "blink.cmp",
    "gitsigns.nvim", "vim-sleuth", "telescope.nvim", "nvim-tree.lua",
    "image.nvim", "codediff.nvim", "CopilotChat.nvim", "copilot.lua", "vim-fugitive",
  }
  for _, name in ipairs(must_stay_deferred) do
    assert(plugins[name], "missing plugin: " .. name)
    assert(plugins[name]._.loaded == nil, "unexpectedly eager: " .. name)
  end
  assert(vim.fn.exists(":GenCommit") == 2, ":GenCommit missing")
  local minimap_opts = require("lazy.core.plugin").values(plugins["mini.map"], "opts", false)
  assert(minimap_opts.integrations and #minimap_opts.integrations == 2, "mini.map integrations merge failed")
  for _, grp in ipairs({
    "config-checktime", "config-tab-reopen", "treesitter-start", "lsp-attach",
    "codediff-line-numbers", "codediff-minimap", "markview-markdown", "lualine",
  }) do
    assert(#vim.api.nvim_get_autocmds({ group = grp }) > 0, "empty augroup: " .. grp)
  end
  print("OK")
' +qa
```
Also spot-check headless startup median (3 runs of `nvim --headless --startuptime`) to confirm no regression from the ~24.5ms baseline.
Expected: `nvim smoke test passed`, `OK`, and startup time ~25–30ms.

- [ ] **Step 9: Commit**

```bash
git add packages/nvim/.config/nvim/lua/plugins/ packages/nvim/.config/nvim/init.lua
git commit -m "refactor(nvim): split plugin specs into domain-grouped lua/plugins modules"
```
