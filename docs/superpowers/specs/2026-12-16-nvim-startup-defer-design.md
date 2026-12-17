# Neovim startup deferral design

**Goal:** cut bare-nvim/headless startup (~66ms warm baseline, 3-run median) by deferring eagerly-loaded plugins behind lazy.nvim triggers, without changing behavior once a real file is opened.

Source: audit issue #3 §1 (startup). The audit's line numbers are ~2 months stale (init.lua was 788 lines in early Oct, 1278 at HEAD); substance was re-verified against HEAD on 2026-12-16.

## What stays eager

- `lualine.nvim` — statusline from the first frame
- `markview.nvim` — upstream advises against lazy.nvim `ft`/`event` for it
- `nvim-treesitter` — highlighting can trigger for any buffer (its `install()` cost is gated instead, below)
- `nvim-web-devicons` — dependency of lualine/tree/markview

## Deferrals

| Plugin | Trigger | Notes |
| --- | --- | --- |
| mason-lspconfig (+ nvim-lspconfig, mason deps) | `event = {"BufReadPre","BufNewFile"}` | servers enable on first file open, ahead of FileType attach |
| mason.nvim | `cmd = "Mason"` | still loads as mason-lspconfig's dependency |
| blink.cmp | `event = {"BufReadPre","BufNewFile","InsertEnter"}` | blink registers `vim.lsp.config("*")` capabilities at plugin load; BufReadPre keeps that ahead of LSP client init (FileType) |
| telescope.nvim | `cmd = "Telescope"` + `keys` (`<C-p>`, `<leader>s`) | mappings move from `config` into the spec; `doc_dirs` hoisted to a file-level local shared by `config` and the `<leader>s` handler |
| nvim-tree.lua | `cmd = {"NvimTreeToggle","NvimTreeOpen","NvimTreeFocus","NvimTreeFindFile"}` + `keys` (`<C-n>`) | lualine's tree button calls `:NvimTreeToggle`, itself a cmd trigger |
| image.nvim | `cond = #vim.api.nvim_list_uis() > 0` + `event = {"BufReadPre","BufNewFile"}` | **deviation from the audit's VeryLazy:** image.nvim's setup registers its hijack autocmds on `WinNew`/`BufWinEnter`, which have already fired for a directly-opened image by VeryLazy time — `nvim foo.png` would show binary. BufReadPre loads it before those events. `cond` also kills the headless `cannot query terminal size` error |
| gitsigns.nvim, vim-sleuth | `event = {"BufReadPre","BufNewFile"}` | |
| conform.nvim | `event = {"BufReadPre","BufNewFile","BufWritePre"}` + `cmd = "ConformInfo"` + `keys` (`<leader>f`, modes n+v) | BufWritePre covers `:w` from a never-read scratch buffer |

The deferrals shift cost to first-file-open rather than removing it: `nvim file.ts` pays the same total, bare `nvim` (splash/scratch) and headless runs do not.

## Eager-config costs removed

- mason `registry.refresh()` runs only when one of prettier/biome/shellcheck/shfmt is missing. The registry shipped inside mason.nvim resolves `get_package` without a refresh; refresh is only needed to fetch install specs for a missing tool.
- nvim-treesitter `install()` is gated on missing parsers (diff the wanted list against `get_installed()`) — skips the parser-registry reload when everything is already installed.

## Built-ins disabled

`performance.rtp.disabled_plugins`: `netrwPlugin` (nvim-tree replaces netrw), `tarPlugin`, `zipPlugin`, `gzip`, `tutor`, `tohtml`. Trade-off: opening `.gz`/`.tar`/`.zip` files inside nvim no longer auto-decompresses/browses them — use `zcat`/`tar` in a terminal instead.

## Verification

Per group, headless: `./scripts/nvim-smoke.sh` passes, `nvim --headless --startuptime` 3-run median recorded, deferred set confirmed via `require("lazy").plugins()`.

GUI-only behaviors for the user to spot-check at the end: directly opening a `.png` renders; completion + LSP work in the first file opened; format-on-save works; `<C-p>`, `<C-n>`, `<leader>s`, `<leader>f` and the lualine tree button all still trigger correctly.
