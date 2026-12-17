# Lua Formatting & Lua Tooling Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add committed Lua formatting (`stylua`) and LSP tooling (`lua_ls`) to the nvim config, normalize all tracked Lua files to the chosen style, and gate formatting in the smoke script.

**Architecture:** `.stylua.toml` owns the style (tabs, per user decision); `stylua` is auto-installed by the existing mason-registry loop in `lua/plugins/lsp.lua` and wired into conform's `formatters_by_ft`; `lua_ls` joins `mason-lspconfig`'s `ensure_installed` with minimal settings via `vim.lsp.config`. The reformat pass is its own `style` commit after the config `chore` commit, with the smoke-script gate landing in the style commit (the gate would fail the chore commit otherwise, since the tree isn't formatted yet).

**Tech Stack:** stylua, lua-language-server, mason/mason-lspconfig, conform.nvim, Neovim 0.12+, GNU Stow.

**Spec:** `docs/superpowers/specs/2026-12-17-nvim-lua-formatting-design.md`

## Global Constraints

- Indentation is tabs (`indent_type = "Tabs"`), `column_width = 100`, `quote_style = "AutoPreferDouble"` (user decision, verbatim).
- `stylua` comes from mason only — do NOT add it to `BREW_PACKAGES` in `install.sh`. A one-off local `brew install stylua` is allowed purely to execute the reformat pass; it is not committed anywhere.
- No behavioral changes: no keymaps, plugin specs, options, or startup deferrals change in this work. Formatting only.
- Do not add `lazydev.nvim` (remains a §3 decision).
- After creating any new file under `packages/nvim/`, run `stow --no-folding --dir=packages --target="$HOME" --restow nvim` before verifying.
- `./scripts/nvim-smoke.sh` must be green after every commit; the pre-commit hook runs it automatically when `packages/nvim/` is touched.
- Conventional Commits, no agent attribution.
- `local.lua` is gitignored — never format or commit it.

## Review Focus

- **Smoke gate ordering:** if the stylua check lands before the reformat, pre-commit fails on the unformatted theme files. The gate goes in the `style` commit, after `stylua --check` is already clean.
- **stylua binary presence in the gate:** mason installs to `~/.local/share/nvim/mason/bin`, which is NOT on the shell PATH — the smoke check must look there too, or the gate silently never runs.
- **`"${3rd}/luv/library"` expansion:** lua-language-server itself expands `${3rd}` to its bundled libraries dir — do not "fix" it to an absolute path; it works with mason's lua_ls.
- **Headless mason install:** the mason registry loop returns early when `#vim.api.nvim_list_uis() == 0` (existing guard), so the smoke test never blocks on installs — keep that intact when adding `stylua` to the list.
- **conform format-on-save fallback:** adding `lua = { "stylua" }` must not disturb the `lsp_format = "fallback"` behavior for filetypes without a formatter.

---

### Task 1: Add stylua config, conform wiring, and lua_ls

**Files:**
- Create: `packages/nvim/.config/nvim/.stylua.toml`
- Modify: `packages/nvim/.config/nvim/lua/plugins/conform.lua`
- Modify: `packages/nvim/.config/nvim/lua/plugins/lsp.lua`

**Interfaces:**
- Produces: `stylua` binary installed by mason on interactive boots; conform formats Lua buffers with stylua; `lua_ls` attaches to Lua buffers with `vim.*` resolved.

- [ ] **Step 1: Create `packages/nvim/.config/nvim/.stylua.toml`**

```toml
indent_type = "Tabs"
indent_width = 4
column_width = 100
quote_style = "AutoPreferDouble"
```

- [ ] **Step 2: Wire stylua into conform**

In `packages/nvim/.config/nvim/lua/plugins/conform.lua`, add to `formatters_by_ft` (keep the existing comment style):

```lua
lua = { "stylua" },
```

- [ ] **Step 3: Add stylua to the mason install loop**

In `packages/nvim/.config/nvim/lua/plugins/lsp.lua`, in the `mason.nvim` spec's registry loop, extend the list:

```lua
for _, name in ipairs({ "prettier", "biome", "shellcheck", "shfmt", "stylua" }) do
```

- [ ] **Step 4: Add lua_ls to ensure_installed + settings**

In the `mason-lspconfig.nvim` spec: add `"lua_ls"` to `ensure_installed` (after `"ts_ls"`), and register its settings in the spec's `init` function (before the `LspAttach` autocmd) so mason-lspconfig's auto-enable picks them up:

```lua
vim.lsp.config("lua_ls", {
	settings = {
		Lua = {
			runtime = { version = "LuaJIT" },
			workspace = {
				library = {
					vim.env.VIMRUNTIME .. "/lua",
					"${3rd}/luv/library",
				},
				checkThirdParty = false,
			},
			diagnostics = { globals = { "vim" } },
		},
	},
})
```

- [ ] **Step 5: Restow and verify boot**

```bash
stow --no-folding --dir=packages --target="$HOME" --restow nvim
test -L "$HOME/.config/nvim/.stylua.toml"
./scripts/nvim-smoke.sh
```

Expected: smoke test passes (headless boot never installs mason packages, so stylua/lua_ls being absent is fine here).

- [ ] **Step 6: Commit**

```bash
git add packages/nvim/.config/nvim/.stylua.toml packages/nvim/.config/nvim/lua/plugins/conform.lua packages/nvim/.config/nvim/lua/plugins/lsp.lua
git commit -m "chore(nvim): add stylua config and lua_ls

Gives the Lua config the same formatter/LSP treatment every other
language in it already has. Formatting normalization follows in a
separate style commit so the diff stays readable."
```

### Task 2: Reformat the tree and gate formatting in the smoke script

**Files:**
- Modify: all tracked `.lua` files under `packages/nvim/.config/nvim/`
- Modify: `scripts/nvim-smoke.sh`

**Interfaces:**
- Consumes: `.stylua.toml` from Task 1.

- [ ] **Step 1: Get a stylua binary for the one-time pass**

```bash
brew install stylua
```

Note: strictly a local runner for the reformat and the smoke gate; mason owns the nvim-side install. Do not add it to `BREW_PACKAGES`.

- [ ] **Step 2: Run the reformat pass**

```bash
cd packages/nvim/.config/nvim
stylua .
git diff --stat
```

Expected: the bulk of the diff is `lua/themes/aero/{init,palette,lualine}.lua` and `lua/splash_quotes.lua` (spaces → tabs); tab-indented files change only where stylua's line-width/quote rules differ. `local.lua` is gitignored and skipped.

- [ ] **Step 3: Add the smoke gate**

In `scripts/nvim-smoke.sh`, before the final `echo "nvim smoke test passed"`:

```bash
# Soft gate: stylua comes from mason (~/.local/share/nvim/mason/bin, not on
# the shell PATH) or brew; skip if neither is present (fresh machine).
stylua_bin="$(command -v stylua || true)"
if [ -z "$stylua_bin" ] && [ -x "$HOME/.local/share/nvim/mason/bin/stylua" ]; then
	stylua_bin="$HOME/.local/share/nvim/mason/bin/stylua"
fi
if [ -n "$stylua_bin" ]; then
	if ! "$stylua_bin" --check "$NVIM_CONFIG"; then
		echo "nvim smoke test: stylua --check failed (run stylua in $NVIM_CONFIG)" >&2
		exit 1
	fi
fi
```

- [ ] **Step 4: Verify the gate passes and would fail**

```bash
./scripts/nvim-smoke.sh
stylua --check packages/nvim/.config/nvim && echo CLEAN
```

Expected: smoke passes, `--check` exits 0. Sanity-check the gate bites by introducing a stray-space edit in a scratch copy if desired (optional).

- [ ] **Step 5: Commit**

```bash
git add packages/nvim/.config/nvim scripts/nvim-smoke.sh
git commit -m "style(nvim): normalize Lua formatting via stylua

Converts the space-indented theme files and splash_quotes.lua to tabs
per .stylua.toml; tab-indented files change only where stylua's width
and quote rules differ. The smoke script now fails on unformatted Lua
when stylua is available (PATH or mason bin)."
```

- [ ] **Step 6: Close the loop on the issue**

Post a short comment on https://github.com/nicholascannon/configs/issues/3 noting the deferred formatting batch is done (commits + smoke gate), mirroring the style of the existing status comments.
