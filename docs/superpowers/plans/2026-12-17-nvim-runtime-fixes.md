# Neovim §1 runtime fixes implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix the eight remaining "Runtime inefficiencies & subtle bugs" from [nicholascannon/configs#3](https://github.com/nicholascannon/configs/issues/3) §1: telescope `.git` scan, per-byte foldtext Treesitter queries, blocking splash git + 30 FPS render overhead, duplicate ESLint-fix autocmds, lualine `BufEnter` polling, blocking `copilot_commit`, and the global `WinEnter` workaround.

**Architecture:** Six independent, individually committed fixes across `packages/nvim/.config/nvim/`: four one-spot plugin fixes, one options simplification (native foldtext), and one contained refactor of `lua/splash.lua`'s render path. No plugin pins/versions change.

**Tech Stack:** Neovim 0.12.4, lazy.nvim (stable, lockfile untouched), LuaJIT FFI (splash renderer).

**Spec:** GitHub issue #3 §1 "Runtime inefficiencies & subtle bugs" (audit) + the design rulings below (recorded from the 2026-12-17 session with Nicholas).

## Design rulings (from this session)

- **FoldText → native.** `opt.foldtext = ""` (C-speed, Treesitter highlighting), deleting the custom `foldtext()` and its per-byte `get_captures_at_pos` loop. Accepted trade-off: closed folds lose the `󰁂 N lines` suffix. `config/options.lua` becomes a plain script (nothing else needs its module table).
- **WinEnter workaround → CodeDiff events.** Root cause reproduced: nvim copies the current window's *local* window-option values into the *global* default when creating a new window (`:help` option-inherit; verified empirically — `nvim_open_win` split from a window with local `number=false` sets `vim.go.number=false`). CodeDiff's nui `Split` mounts the explorer with local `number=false`; every later window created while the explorer is current (layout toggles recreating diff views, etc.) leaks `false` into the global default. The splash self-heals (`restore_chrome` round-trips the global). Fix: reset `vim.go.number/relativenumber` on `User {CodeDiffOpen, CodeDiffClose}` inside the existing `codediff` augroup (both layout-toggle recreations and open/close emit these), dropping the session-long global `WinEnter`. Accepted residual risk: a *manual* split made while focused in the explorer leaks the global until the next CodeDiff open/close.
- **Splash → full static/dynamic render split.** Static layout (quote, build info, recent files, extmarks, bust row range) is built once per layout (on open, window resize, or boot-info/git arrival) and per-frame work drops to rewriting only the ~16 bust rows in place; the dither canvas is reused in place instead of reallocated. `git_parts()` becomes async (callback + `vim.schedule`), same output shape.
- The audit's `search_dirs` duplicate-match half-item is already gone from `telescope.lua`; only the `--glob '!.git/**'` fix remains.

## Global constraints

- Do not change any plugin pins/versions; `lazy-lock.json` must stay untouched.
- The nvim smoke test (`./scripts/nvim-smoke.sh`) must pass before every commit.
- No reformatting or reordering of code beyond the edits each task requires.
- Keep the splash's animation behavior identical (angle, FPS, dither); only the render *path* changes.

## Review focus

- Splash layout rebuilt on stale window dims after a resize → bust rows written to the wrong buffer range (garbled or truncated bust).
- `refresh_boot`/git callback ordering: git parts arriving after boot info rendered → git line never appears (old sync flow guaranteed order; async does not).
- `nvim_buf_set_lines` on the bust range while the cursor sits inside it → cursor jumping; save/restore must cover the per-frame write.
- ESLint fix-all dedup keyed only on group (not buffer) → clears another buffer's autocmd.
- Foldtext change breaking `foldcolumn`/fillchars rendering or the `foldexpr` pairing.
- CodeDiff autocmd registered in `init` (pre-load) moving to `config` (post-load) but `CodeDiff` command still firing the event before `config` runs.

## Ledger

- Ruling: no git worktree (repo is stowed into `$HOME`, verification needs the live symlink); branch `nvim-runtime-fixes` off `main`.

---

### Task 1: telescope live_grep excludes `.git`

**Files:** `packages/nvim/.config/nvim/lua/plugins/telescope.lua`

- [x] `additional_args = { "--hidden", "--glob", "!.git/**" }` on `<leader>s` (mirrors `find_files`'s `find_command`).
- [x] Smoke test; commit `fix(nvim): exclude .git from telescope live_grep`.

### Task 2: dedupe LspEslintFixAll autocmds

**Files:** `packages/nvim/.config/nvim/lua/plugins/lsp.lua`

- [x] In the `eslint` branch of `LspAttach`: `nvim_clear_autocmds({ buffer = bufnr, group = ... })` before creating `BufWritePre`, same shape as `lsp-document-highlight` directly below (keep `clear = false` on the group).
- [x] Headless check: restart `vim.lsp.enable("eslint")`-style re-attach (`:LspRestart`) leaves exactly one `lsp-eslint-fix` `BufWritePre` autocmd per buffer (`:autocmd lsp-eslint-fix`).
- [x] Smoke test; commit `fix(nvim): stop stacking LspEslintFixAll autocmds on LSP restart`.

### Task 3: lualine branch-stat drops BufEnter polling

**Files:** `packages/nvim/.config/nvim/lua/plugins/lualine.lua`

- [x] Remove `BufEnter` from the refresh event list (keep `VimEnter`, `BufWritePost`, `FocusGained`, `DirChanged`, `TermClose`); the 2000 ms throttle stays.
- [x] Smoke test; commit `perf(nvim): drop BufEnter from lualine branch-stat refresh events`.

### Task 4: copilot_commit runs async

**Files:** `packages/nvim/.config/nvim/lua/plugins/copilot.lua`

- [x] Replace `vim.system(...):wait()` with the callback form (`{ stdin = message }`), `vim.schedule` the result notify — UI stays live while pre-commit hooks run.
- [x] Smoke test; commit `perf(nvim): stop blocking the UI while git commit hooks run`.

### Task 5: native foldtext

**Files:** `packages/nvim/.config/nvim/lua/config/options.lua`

- [x] `opt.foldtext = ""`; delete `M.foldtext` and the now-pointless `M` module table (`return M` too) — options.lua becomes a plain script like `keymaps.lua`.
- [x] Headless sanity: fold a TS buffer, confirm native fold text renders (no error from `foldtext` evaluation) and `foldexpr` pairing is untouched.
- [x] Smoke test; commit `perf(nvim): switch to native foldtext, drop per-byte treesitter fold queries`.

### Task 6: CodeDiff line-number reset moves to CodeDiff events

**Files:** `packages/nvim/.config/nvim/lua/plugins/codediff.lua`

- [x] Delete the `init` block (global `WinEnter` + `codediff-line-numbers` augroup).
- [x] In `config`'s existing `codediff` augroup: `User { "CodeDiffOpen", "CodeDiffClose" }` → `vim.go.number = true; vim.go.relativenumber = true`, with the comment carrying the *real* mechanism (nui explorer local `number=false` + window-creation copying current local into the global default), not the audit's incomplete story.
- [x] Headless repro check (the experiment from this session): explorer-mount → layout-toggle window creation → global resets to `true` after the emitted `CodeDiffOpen`.
- [x] Smoke test; commit `refactor(nvim): scope codediff line-number fix to CodeDiff events`.

### Task 7: splash git_parts goes async

**Files:** `packages/nvim/.config/nvim/lua/splash.lua`

- [x] `git_parts(on_result)`: `vim.system` callback chains branch → status; `vim.schedule(on_result{...})`; same output shape (`{}` when branch fails, `"detached"` when empty).
- [x] `open()`: start with `state.git = {}`, fire `git_parts` with a callback that guards `state.closed` and (a) sets `state.git`, (b) if boot info already rendered, re-runs the same info-line fill `refresh_boot` uses and marks the layout dirty — else the next `refresh_boot` pass picks `state.git` up as today.
- [x] Headless verification: bare `nvim` in a git repo, wait >60 frames, assert the info line contains the branch/`clean` part.
- [x] Smoke test; commit `perf(nvim): stop blocking splash first frame on git status`.

### Task 8: splash render splits static layout from animated bust

**Files:** `packages/nvim/.config/nvim/lua/splash.lua`

**Interfaces:**
- Consumes: Task 7's async `git_parts` + `state.git`/dirty-marking.
- Produces: `build_layout(state, win)` (static lines/marks/entries + bust row range, called on open/resize/dirty), `render(state)` reduced to dim-check + bust-row rewrite, `to_canvas` reusing `state.canvas` in place.

- [x] Factor `build_lines`'s static half into `build_layout(state, win)`: top pad, quote/source, info rows, recent-file rows, extmarks, entries, plus the bust row range `[row0, row1)` and the bust `SplashBust` extmarks (rows/cols fixed per layout). Sets whole-buffer lines once.
- [x] `render(state)`: rebuild layout only when win dims changed or layout dirty; per frame write only `nvim_buf_set_lines(buf, row0, row1, bust)` with cursor save/restore around the partial write.
- [x] `refresh_boot` / git arrival set the dirty flag (info line text changes).
- [x] `to_canvas`: canvas stored on `state`, allocated on dim change, zero-filled in place per frame — no per-frame table allocation.
- [x] Headless verification: (a) buffer content matches pre-refactor content for the same angle (golden compare against a stashed `git stash`-free copy — run old and new splash headless with `state.angle` pinned, diff the lines); (b) resize the window headless → layout rebuilds centered; (c) two frames 33 ms apart differ only in bust rows.
- [x] Smoke test; commit `perf(nvim): split splash render into static layout + animated bust rows`.
## Result (2026-12-17)

All eight §1 runtime items done on `nvim-runtime-fixes` (`c353d3b`…`3ccc89b`), smoke green on every commit:

- Task 1 `c353d3b` — telescope live_grep `--glob !.git/**`.
- Task 2 `ed54033` — `lsp-eslint-fix` per-buffer `nvim_clear_autocmds` before create.
- Task 3 `1dcb80d` — lualine branch-stat refresh events drop `BufEnter`.
- Task 4 `de7f791` — `copilot_commit` uses the `vim.system` callback; no `:wait()`.
- Task 5 `1a45c94` — `opt.foldtext = ""`; `config/options.lua` is a plain script now.
- Task 6 `15b21a5` — line-number reset moved to `User {CodeDiffOpen,CodeDiffClose}` in the existing `codediff` augroup; the session-long global `WinEnter` is gone. Headless-verified against the real plugin (`go.number` stays `true` through an open).
- Task 7 `1a6f0e1` — `git_parts(on_result)` async (`vim.system` chain + `vim.schedule`); info line re-renders on arrival (headless: `6/22 plugins · main · 1 changed` appeared ~2s in).
- Task 8 `3ccc89b` — static layout (lines/marks/entries/bust range) built once per layout, per frame rewrites only the bust rows; dither canvas zero-filled in place. **Verification caught a real bug before commit:** the first cut wrote `bust_lines` raw, losing the row indent (bust pinned to col 0); fixed by re-applying `layout.indent` in `render`. Verified live in a rex pane: renders, animation advances, a *real* pane resize (split) rebuilds and recenters both directions, `SplashBust` marks stay valid, per-frame buffer diff confined to the bust range.

Notable findings while executing: Neovim copies the current window's *local* window-option values into the *global* default on every window creation, which is the real mechanism behind the audit's "explorer rewrites the global default" (the audit's own story was incomplete — the nui mount is a *local* write; the leak happens at the next split). Headless nvim ignores `nvim_win_set_width/height`, so the resize path can only be exercised with a real UI or by faking `nvim_win_get_width`.
