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

- [ ] `additional_args = { "--hidden", "--glob", "!.git/**" }` on `<leader>s` (mirrors `find_files`'s `find_command`).
- [ ] Smoke test; commit `fix(nvim): exclude .git from telescope live_grep`.

### Task 2: dedupe LspEslintFixAll autocmds

**Files:** `packages/nvim/.config/nvim/lua/plugins/lsp.lua`

- [ ] In the `eslint` branch of `LspAttach`: `nvim_clear_autocmds({ buffer = bufnr, group = ... })` before creating `BufWritePre`, same shape as `lsp-document-highlight` directly below (keep `clear = false` on the group).
- [ ] Headless check: restart `vim.lsp.enable("eslint")`-style re-attach (`:LspRestart`) leaves exactly one `lsp-eslint-fix` `BufWritePre` autocmd per buffer (`:autocmd lsp-eslint-fix`).
- [ ] Smoke test; commit `fix(nvim): stop stacking LspEslintFixAll autocmds on LSP restart`.

### Task 3: lualine branch-stat drops BufEnter polling

**Files:** `packages/nvim/.config/nvim/lua/plugins/lualine.lua`

- [ ] Remove `BufEnter` from the refresh event list (keep `VimEnter`, `BufWritePost`, `FocusGained`, `DirChanged`, `TermClose`); the 2000 ms throttle stays.
- [ ] Smoke test; commit `perf(nvim): drop BufEnter from lualine branch-stat refresh events`.

### Task 4: copilot_commit runs async

**Files:** `packages/nvim/.config/nvim/lua/plugins/copilot.lua`

- [ ] Replace `vim.system(...):wait()` with the callback form (`{ stdin = message }`), `vim.schedule` the result notify — UI stays live while pre-commit hooks run.
- [ ] Smoke test; commit `perf(nvim): stop blocking the UI while git commit hooks run`.

### Task 5: native foldtext

**Files:** `packages/nvim/.config/nvim/lua/config/options.lua`

- [ ] `opt.foldtext = ""`; delete `M.foldtext` and the now-pointless `M` module table (`return M` too) — options.lua becomes a plain script like `keymaps.lua`.
- [ ] Headless sanity: fold a TS buffer, confirm native fold text renders (no error from `foldtext` evaluation) and `foldexpr` pairing is untouched.
- [ ] Smoke test; commit `perf(nvim): switch to native foldtext, drop per-byte treesitter fold queries`.

### Task 6: CodeDiff line-number reset moves to CodeDiff events

**Files:** `packages/nvim/.config/nvim/lua/plugins/codediff.lua`

- [ ] Delete the `init` block (global `WinEnter` + `codediff-line-numbers` augroup).
- [ ] In `config`'s existing `codediff` augroup: `User { "CodeDiffOpen", "CodeDiffClose" }` → `vim.go.number = true; vim.go.relativenumber = true`, with the comment carrying the *real* mechanism (nui explorer local `number=false` + window-creation copying current local into the global default), not the audit's incomplete story.
- [ ] Headless repro check (the experiment from this session): explorer-mount → layout-toggle window creation → global resets to `true` after the emitted `CodeDiffOpen`.
- [ ] Smoke test; commit `refactor(nvim): scope codediff line-number fix to CodeDiff events`.

### Task 7: splash git_parts goes async

**Files:** `packages/nvim/.config/nvim/lua/splash.lua`

- [ ] `git_parts(on_result)`: `vim.system` callback chains branch → status; `vim.schedule(on_result{...})`; same output shape (`{}` when branch fails, `"detached"` when empty).
- [ ] `open()`: start with `state.git = {}`, fire `git_parts` with a callback that guards `state.closed` and (a) sets `state.git`, (b) if boot info already rendered, re-runs the same info-line fill `refresh_boot` uses and marks the layout dirty — else the next `refresh_boot` pass picks `state.git` up as today.
- [ ] Headless verification: bare `nvim` in a git repo, wait >60 frames, assert the info line contains the branch/`clean` part.
- [ ] Smoke test; commit `perf(nvim): stop blocking splash first frame on git status`.

### Task 8: splash render splits static layout from animated bust

**Files:** `packages/nvim/.config/nvim/lua/splash.lua`

**Interfaces:**
- Consumes: Task 7's async `git_parts` + `state.git`/dirty-marking.
- Produces: `build_layout(state, win)` (static lines/marks/entries + bust row range, called on open/resize/dirty), `render(state)` reduced to dim-check + bust-row rewrite, `to_canvas` reusing `state.canvas` in place.

- [ ] Factor `build_lines`'s static half into `build_layout(state, win)`: top pad, quote/source, info rows, recent-file rows, extmarks, entries, plus the bust row range `[row0, row1)` and the bust `SplashBust` extmarks (rows/cols fixed per layout). Sets whole-buffer lines once.
- [ ] `render(state)`: rebuild layout only when win dims changed or layout dirty; per frame write only `nvim_buf_set_lines(buf, row0, row1, bust)` with cursor save/restore around the partial write.
- [ ] `refresh_boot` / git arrival set the dirty flag (info line text changes).
- [ ] `to_canvas`: canvas stored on `state`, allocated on dim change, zero-filled in place per frame — no per-frame table allocation.
- [ ] Headless verification: (a) buffer content matches pre-refactor content for the same angle (golden compare against a stashed `git stash`-free copy — run old and new splash headless with `state.angle` pinned, diff the lines); (b) resize the window headless → layout rebuilds centered; (c) two frames 33 ms apart differ only in bust rows.
- [ ] Smoke test; commit `perf(nvim): split splash render into static layout + animated bust rows`.