return {
	-- Formatting (replaces coc-prettier)
	{
		"stevearc/conform.nvim",
		opts = {
			-- biome only runs if the project actually has a biome config;
			-- otherwise conform falls through to prettier. ESLint's own
			-- fixAll runs separately through its language server (see LspAttach).
			formatters_by_ft = {
				javascript = { "biome", "prettier", stop_after_first = true },
				typescript = { "biome", "prettier", stop_after_first = true },
				javascriptreact = { "biome", "prettier", stop_after_first = true },
				typescriptreact = { "biome", "prettier", stop_after_first = true },
				json = { "biome", "prettier", stop_after_first = true },
				yaml = { "prettier" },
				html = { "prettier" },
				css = { "prettier" },
				markdown = { "prettier" },
				go = { "goimports" },
			},
			formatters = {
				biome = { require_cwd = true },
			},
			-- Falls back to LSP formatting for filetypes with no formatter above.
			format_on_save = { timeout_ms = 1000, lsp_format = "fallback" },
		},
		config = function(_, opts)
			require("conform").setup(opts)
			-- <leader>f formats buffer (replaces coc :Format). Mirrors the
			-- format-on-save order: conform's formatter first, then ESLint's own
			-- fixAll — conform.format() only runs the formatters above, it doesn't
			-- know about LspEslintFixAll.
			vim.keymap.set({ "n", "v" }, "<leader>f", function()
				require("conform").format({ async = true, lsp_format = "fallback" }, function()
					if #vim.lsp.get_clients({ bufnr = 0, name = "eslint" }) > 0 then
						vim.cmd("LspEslintFixAll")
					end
				end)
			end, { silent = true })
		end,
	},

	-- LSP: installer + config
	{
		"mason-org/mason.nvim",
		cmd = "Mason",
		opts = {},
		config = function(_, opts)
			require("mason").setup(opts)
			-- Headless runs (the smoke test) quit before an install could finish.
			if #vim.api.nvim_list_uis() == 0 then
				return
			end
			-- mason-lspconfig's ensure_installed only accepts LSP servers, so the
			-- formatters conform runs and the tools bashls shells out to are installed
			-- here.
			local registry = require("mason-registry")
			registry.refresh(vim.schedule_wrap(function()
				for _, name in ipairs({ "prettier", "biome", "shellcheck", "shfmt" }) do
					local ok, pkg = pcall(registry.get_package, name)
					if ok and not pkg:is_installed() and not pkg:is_installing() then
						pkg:install()
					end
				end
			end))
		end,
	},
	{
		"mason-org/mason-lspconfig.nvim",
		dependencies = {
			"mason-org/mason.nvim",
			"neovim/nvim-lspconfig",
		},
		event = { "BufReadPre", "BufNewFile" },
		init = function()
			local map = vim.keymap.set

			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("lsp-attach", { clear = true }),
				callback = function(args)
					local bufnr = args.buf
					local o = function(desc)
						return { buffer = bufnr, silent = true, desc = desc }
					end
					-- definition commonly returns multiple locations for types (e.g. TS
					-- declaration merging), which triggers Neovim's default loclist
					-- panel; jump straight to the first match instead.
					map("n", "gd", function()
						vim.lsp.buf.definition({
							on_list = function(list)
								vim.fn.setloclist(0, list.items)
								vim.cmd.lfirst()
							end,
						})
					end, o("goto definition"))
					map("n", "K", function()
						vim.lsp.buf.hover({ border = "solid" })
					end, o("hover"))
					map("n", "gy", vim.lsp.buf.type_definition, o("goto type definition"))
					map("n", "gi", vim.lsp.buf.implementation, o("goto implementation"))
					-- nowait: Neovim's global grr/grn/gra/gri/grt defaults share the "gr"
					-- prefix, so without it this waits out timeoutlen before firing.
					map("n", "gr", vim.lsp.buf.references, vim.tbl_extend("force", o("references"), { nowait = true }))
					map("n", "<leader>rn", vim.lsp.buf.rename, o("rename"))
					map("n", "<leader>ca", vim.lsp.buf.code_action, o("code action"))

					local client = vim.lsp.get_client_by_id(args.data.client_id)

					-- ESLint's own fixAll (import sort, etc.) runs through its language
					-- server, not a CLI formatter — eslint_d would need a separate global
					-- install most projects don't have. Runs after conform's prettier pass
					-- (registered first, at startup); eslint-config-prettier disables the
					-- stylistic rules that would otherwise fight it.
					if client and client.name == "eslint" then
						vim.api.nvim_create_autocmd("BufWritePre", {
							group = vim.api.nvim_create_augroup("lsp-eslint-fix", { clear = false }),
							buffer = bufnr,
							command = "LspEslintFixAll",
						})
					end

					-- Highlights other occurrences of the symbol under the cursor while
					-- idle; clears on cursor move.
					if client and client:supports_method("textDocument/documentHighlight") then
						local group = vim.api.nvim_create_augroup("lsp-document-highlight", { clear = false })
						vim.api.nvim_clear_autocmds({ buffer = bufnr, group = group })
						vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
							group = group,
							buffer = bufnr,
							callback = vim.lsp.buf.document_highlight,
						})
						vim.api.nvim_create_autocmd("CursorMoved", {
							group = group,
							buffer = bufnr,
							callback = vim.lsp.buf.clear_references,
						})
					end
				end,
			})

			-- Diagnostic navigation (replaces coc [g / ]g)
			map("n", "[g", function()
				vim.diagnostic.jump({ count = -1, float = true })
			end, { silent = true })
			map("n", "]g", function()
				vim.diagnostic.jump({ count = 1, float = true })
			end, { silent = true })

			-- <Esc> closes the hover/diagnostic float without moving the cursor. Targets
			-- only that float (vim.lsp.util tracks it per buffer), so other floats like
			-- the minimap stay open.
			map("n", "<Esc>", function()
				local win = vim.b.lsp_floating_preview
				if win and vim.api.nvim_win_is_valid(win) then
					vim.api.nvim_win_close(win, true)
				end
			end, { desc = "Close hover float" })

			vim.diagnostic.config({ virtual_text = true, float = { border = "solid" } })
		end,
		-- mason-lspconfig auto-enables installed servers on nvim 0.11+, and
		-- blink.cmp registers its completion capabilities via vim.lsp.config("*").
		opts = {
			ensure_installed = {
				"ts_ls",
				"bashls",
				"eslint",
				"jsonls",
				"yamlls",
				"dockerls",
				"emmet_ls",
				"prismals",
				"gopls",
				"terraformls",
				"tflint",
			},
		},
	},
}
