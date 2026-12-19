# Nvim snacks.nvim + vtsls swap implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace `telescope.nvim` (with plenary/fzf-native and its `master` pin) and `3rd/image.nvim` with `folke/snacks.nvim` (picker + image modules only), and swap `ts_ls` → `vtsls` — the two §3 replacements from [issue #3](https://github.com/nicholascannon/configs/issues/3).

**Architecture:** One new lazy spec (`lua/plugins/snacks.lua`) replacing two deleted ones (`telescope.lua`, `image.lua`), killing the custom image previewer wiring and the WebP VP8X/VP8L monkey-patch; a one-line `ensure_installed` swap in `lsp.lua`. `lazy-lock.json` updates deliberately this time. Comment-only touch-ups in `splash.lua`, `codediff.lua`, `install.sh` where they name the old plugins.

**Tech Stack:** Neovim 0.12.4, lazy.nvim, folke/snacks.nvim, mason-lspconfig + vtsls, Ghostty kitty graphics protocol, ImageMagick CLI.

**Spec:** `docs/superpowers/specs/2026-12-18-nvim-snacks-vtsls-design.md`

## Global constraints

- Only snacks' `picker` + `image` modules enabled; every default-enabled module explicitly disabled; `picker.ui_select = false`.
- No new keymaps beyond the two picker triggers (`<C-p>`, `<leader>s`); snacks defaults otherwise.
- Search parity with today's pickers: hidden files included, gitignored files excluded, `.git` excluded (today: `rg --files --hidden --glob '!.git/**'` and `live_grep --hidden --glob !.git/**`).
- `lazy-lock.json` must change: `snacks.nvim` added; `telescope.nvim`, `plenary.nvim`, `telescope-fzf-native.nvim`, `image.nvim` removed. No other lockfile churn.
- `./scripts/nvim-smoke.sh` green before every commit.
- `install.sh`: comment-only changes allowed.
- Branch `nvim-snacks-vtsls` off `main`; no git worktree (repo is stowed into `$HOME`; live-symlink verification needs the working copy).

## Design rulings (from this session)

- **Headless guard stays spec-level.** The whole snacks spec gets `cond = function() return #vim.api.nvim_list_uis() > 0 end` (same reason as the old `image.lua`: headless nvim has no terminal to query). Consequence: the smoke test can't load snacks, so picker/image behavior is verified live in a real Ghostty/rex pane — headless smoke only guards the rest of the config.
- **Keymap stance.** Keep snacks defaults — the user's daily keys (`<C-n>`/`<C-p>`/`<C-j>`/`<C-k>`, `<CR>`, `<Tab>`, Esc → normal mode with `j`/`k`/`gg`/`G`, `i` back to insert) are already Telescope-identical. Preview-scroll/split deltas are unused by the user; do **not** add the docs' opt-in Esc-to-close mapping (user wants Esc → normal mode).
- **Files/grep parity pinned:** `Snacks.picker.files({ hidden = true, ignored = false, exclude = { ".git" } })` and same opts on `Snacks.picker.grep`. `ignored = false` is explicit regardless of snacks' defaults (verify empirically: gitignored files absent, dotfiles present, `.git/` absent). If `exclude` turns out not to be the supported mechanism on these finders, use whatever proc-based finder option achieves it — the observable result is the requirement.
- **Module disabling is data-driven:** diff snacks' own default config (in the plugin's `lua/snacks/config.lua`) for which modules default to `enabled = true`; write an explicit `enabled = false` for each except `picker` and `image`. Do not rely on memory of snacks' defaults.
- **Image:** `image = { doc = { enabled = false } }` (markview keeps markdown). Formats list stays default (already covers png/jpg/gif/webp/avif/heic). No monkey-patches — ImageMagick handles webp.
- **Stale `ts_ls` mason package:** left installed (harmless, no auto-removal); `:MasonUninstall typescript-language-server` is optional user follow-up. `install.sh` line 28 keeps it for Claude Code's plugin — untouched.

## Review focus

- `.git/` or gitignored files appearing in `<C-p>` / `<leader>s` results — snacks' finder defaults differ from our pinned opts; each gets a live check in Task 1.
- Esc closing the picker instead of dropping to normal mode (the docs' opt-in mapping accidentally applied) — live check in Task 1.
- snacks.image inline markdown rendering colliding with markview (`doc.enabled` left true) — live check on a markdown file with an image.
- A default-enabled snacks module (scroll, indent, statuscolumn, notifier, …) silently changing unrelated editor behavior — Task 1 diffs snacks' defaults.
- Headless smoke failing on a terminal query — the spec-level `cond` guard; Task 1's smoke run.
- vtsls not attaching on TS buffers (mason package name mismatch) while stale `ts_ls` keeps attaching — Task 2's `:LspInfo` check must show vtsls and *only* vtsls.

---

### Task 1: snacks.nvim replaces telescope + image.nvim

**Files:**
- Create: `packages/nvim/.config/nvim/lua/plugins/snacks.lua`
- Delete: `packages/nvim/.config/nvim/lua/plugins/telescope.lua`, `packages/nvim/.config/nvim/lua/plugins/image.lua`
- Modify (comments only): `packages/nvim/.config/nvim/lua/splash.lua` (~line 319, "from telescope while the splash is showing"), `packages/nvim/.config/nvim/lua/plugins/codediff.lua` (~line 88, "drawn over image.nvim's render"), `install.sh` (line 23, imagemagick comment)
- Updates via `:Lazy sync`: `packages/nvim/.config/nvim/lazy-lock.json`

**Interfaces:**
- Produces: global `Snacks` API with `Snacks.picker.files(opts)` / `Snacks.picker.grep(opts)` behind `<C-p>` / `<leader>s`; `Snacks.image` rendering image buffers in Ghostty. Task 2 is independent (no shared symbols).

- [ ] Write `lua/plugins/snacks.lua`: single lazy spec for `folke/snacks.nvim` with (a) the headless `cond` guard + its rationale comment, (b) `keys = { "<C-p>" → Snacks.picker.files({...}), "<leader>s" → Snacks.picker.grep({...}) }` with the parity opts from Design rulings, (c) `opts = { picker = { layout = { preset = "telescope" }, ui_select = false }, image = { doc = { enabled = false } } }` plus explicit `enabled = false` for every otherwise-default-enabled module per the plugin's own default config. Top-of-file comment states the module policy (picker + image only).
- [ ] Delete `telescope.lua` and `image.lua`; update the three comment references (`splash.lua`, `codediff.lua`, `install.sh`).
- [ ] Restow: `stow --no-folding --dir=packages --target="$HOME" --restow nvim` (AGENTS.md rule for added/removed files).
- [ ] Run `:Lazy sync` (updates lockfile: snacks in, the four specs out). Confirm lockfile diff shows exactly those five changes.
- [ ] Live verification in a real Ghostty pane (rex): `<C-p>` opens, lists hidden dotfiles, **no** `.git/` entries, **no** gitignored files; previewing a webp and a png renders via kitty protocol; `<leader>s` live-greps with the same exclusions; Esc drops to normal mode, `j`/`k`/`gg` move the selection, `i` re-enters insert; opening a markdown file with images shows markview rendering only (no snacks inline image); `nvim foo.png` renders the image full-window; `?` inside the picker shows help (spec parsed sanely).
- [ ] `./scripts/nvim-smoke.sh` — expected green (snacks never loads headless; guard holds).
- [ ] Commit: `git add` the new/deleted/comment files + `lazy-lock.json`; message `feat(nvim): replace telescope and image.nvim with snacks.nvim` (body: drops the master-branch pin, the fzf-native make build, the custom previewer wiring, and the webp header monkey-patch; snacks.picker previews images natively and snacks.image converts via ImageMagick).

### Task 2: vtsls replaces ts_ls

**Files:**
- Modify: `packages/nvim/.config/nvim/lua/plugins/lsp.lua` (line 153)

**Interfaces:**
- Consumes: nothing from Task 1. mason-lspconfig auto-enables on nvim 0.11+; blink registers capabilities via `vim.lsp.config("*")`.

- [ ] In `ensure_installed`: `"ts_ls"` → `"vtsls"`. Confirm with a repo grep that no other config references `ts_ls` or `typescript-language-server` (nvim config only — `install.sh` line 28 is Claude Code's and stays).
- [ ] Open a TS/TSX file in a real pane; mason installs `vtsls` on first run; `:LspInfo` shows `vtsls` attached (and no `ts_ls`). Sanity-check completion + hover work (blink capabilities registered).
- [ ] `./scripts/nvim-smoke.sh` — expected green.
- [ ] Commit: `feat(nvim): swap ts_ls for vtsls` (body: vtsls wraps the actual VS Code TS extension, tracks upstream; install.sh keeps typescript-language-server for Claude Code's plugin).
