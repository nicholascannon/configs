-- Formatting (replaces coc-prettier)
return {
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
				lua = { "stylua" },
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
}
