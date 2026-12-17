return {
	-- Treesitter (replaces syntax on + polyglot).
	-- Uses the `main` branch — the only branch compatible with Neovim 0.12.
	-- (master is archived and crashes on 0.12: match[id] became a node list,
	--  breaking its query_predicates -> "attempt to call method 'range'".)
	{
		"nvim-treesitter/nvim-treesitter",
		branch = "main",
		lazy = false,
		build = ":TSUpdate",
		config = function()
			-- NOTE: markdown/markdown_inline are intentionally omitted — Neovim
			-- bundles those parsers, and nvim-treesitter's installer currently
			-- fails to fetch the markdown grammar (its archive uses a "split_parser"
			-- branch dir but the installer expects "-master"). Bundled parser +
			-- these queries highlight markdown fine without installing.
			require("nvim-treesitter").install({
				"typescript",
				"tsx",
				"javascript",
				"json",
				"yaml",
				"dockerfile",
				"html",
				"css",
				"lua",
				"bash",
				"prisma",
				"terraform",
				"hcl",
				"go",
			})
			-- Highlighting/indent are enabled per-buffer (main-branch model).
			-- Broad autocmd: start treesitter for any buffer whose language has a
			-- parser installed; silently no-op otherwise.
			vim.api.nvim_create_autocmd("FileType", {
				group = vim.api.nvim_create_augroup("treesitter-start", { clear = true }),
				callback = function()
					if pcall(vim.treesitter.start) then
						vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
					end
				end,
			})
		end,
	},

	-- Pins the enclosing function/class header at the top of the window.
	{
		"nvim-treesitter/nvim-treesitter-context",
		event = "VeryLazy",
		opts = { max_lines = 3 },
	},
}
