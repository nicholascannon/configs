# Nvim: snacks.nvim picker/image + vtsls swap

Implements the two §3 replacement suggestions from issue #3 (the "worth
considering as additions" list is explicitly out of scope). Sections 1–2 of
the issue are already done.

## Intent

Replace `telescope.nvim` (with its `plenary.nvim` and `telescope-fzf-native`
(`make` build) dependencies and its `master`-branch pin) and
`3rd/image.nvim` with `folke/snacks.nvim` — only its `picker` and `image`
modules — and swap the TypeScript language server from `ts_ls` to `vtsls`.

## Why

- The current setup carries ~60 lines of custom image.nvim previewer wiring in
  `lua/plugins/telescope.lua` and a 30-line WebP VP8X/VP8L header monkey-patch
  in `lua/plugins/image.lua`. snacks.picker's default file previewer delegates
  to a built-in kitty-protocol image previewer, and snacks.image converts via
  the already-installed ImageMagick CLI, so all of that goes away. One plugin
  replaces four specs and drops the build step and the branch pin.
- vtsls wraps the actual VS Code TypeScript extension (minimal patches, tracks
  upstream) vs ts_ls's third-party wrapper; faster and lower-memory in large TS
  monorepos. `install.sh` keeps `typescript-language-server` for Claude Code's
  plugin independently.

## Goals

- `<C-p>` files picker and `<leader>s` live grep behave as today: hidden files
  included, `.git` excluded, gitignore respected.
- Pickers feel like vim buffers: Esc → normal mode, `j`/`k`/`gg`/`G` navigation,
  `i` back to insert — all snacks defaults, no custom keymaps needed.
- Image preview inside `<C-p>` and direct `nvim foo.png` rendering keep working
  in Ghostty (kitty protocol), including webp.
- markview keeps sole ownership of markdown rendering.
- Headless smoke test keeps passing.

## Non-goals

- No other snacks modules (scroll, indent, statuscolumn, notifier, words, …) —
  explicitly disabled.
- No `vim.ui.select` replacement: `ui_select = false`; Telescope never handled
  it, so behavior is unchanged (easy to flip on later if wanted).
- No `install.sh` changes.
- No new plugins from the issue's "additions" list.

## Approaches considered

1. **snacks.nvim (chosen)** — one plugin replaces four specs, drops both
   monkey-patches and the fzf-native build; built-in image preview; telescope
   layout preset keeps the current look. Trade-off: multi-module suite
   dependency (we opt into 2 modules), and preview-scroll/split keys differ
   from Telescope defaults — but the user doesn't use those.
2. **fzf-lua + keep image.nvim** — single-purpose picker, `fzf` already
   installed, but the monkey-patches and previewer wiring stay.
3. **Keep Telescope** — works today, but keeps the pin, the build, and ~90
   lines of maintenance surface across two files.

## Decisions

- Only `picker` + `image` enabled in opts; all other modules off;
  `ui_select = false`.
- Layout `preset = "telescope"` (list left, preview right).
- Keep snacks' default keymaps: the keys in daily use (`<C-n>/<C-p>/<C-j>/<C-k>`,
  `<CR>`, `<Tab>`, Esc → normal mode) are already identical to Telescope's.
- `Snacks.picker.files()` / `Snacks.picker.grep()` with `hidden = true` and
  `.git` excluded — parity with today's rg invocations. Keys live on the lazy
  spec so snacks stays lazy-loaded.
- Image: `doc = { enabled = false }` so markview keeps markdown; keep the
  headless `cond` guard from `image.lua` for the smoke test.
- vtsls: swap `"ts_ls"` → `"vtsls"` in mason-lspconfig `ensure_installed`
  only; nvim 0.11+ `vim.lsp.config` handles the rest.
- Restow nvim after adding/removing plugin files.

## Verification

- `./scripts/nvim-smoke.sh`
- Headless checks: telescope/image specs absent from lazy.nvim's plugin list,
  snacks present but not eagerly loaded.
- Manual in Ghostty: `<C-p>` (preview a webp and a png), `<leader>s`, Esc →
  normal-mode navigation, `nvim foo.png` renders, TS file shows vtsls attached
  (`:LspInfo`).
