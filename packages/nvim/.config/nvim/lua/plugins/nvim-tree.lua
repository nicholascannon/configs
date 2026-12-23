-- File explorer (replaces NERDTree)
return {
	{
		"nvim-tree/nvim-tree.lua",
		-- Register directory handling before the startup buffer is entered.
		lazy = vim.fn.isdirectory(vim.fn.argv(0)) == 0,
		cmd = { "NvimTreeToggle", "NvimTreeOpen", "NvimTreeFocus", "NvimTreeFindFileToggle" },
		keys = { { "<C-n>", "<cmd>NvimTreeToggle<CR>", silent = true, desc = "Toggle file tree" } },
		dependencies = { "nvim-tree/nvim-web-devicons" },
		opts = {
			-- Show everything: dotfiles + gitignored (so superpowers docs under a
			-- gitignored docs/ are visible). git status icons stay on.
			filters = { dotfiles = false, git_ignored = false },
			update_focused_file = { enable = true },
			-- Tree persists across tabs like a VSCode/Zed sidebar instead of being
			-- scoped to the tab it was opened in.
			tab = { sync = { open = true, close = true } },
			on_attach = function(bufnr)
				require("nvim-tree.api").config.mappings.default_on_attach(bufnr)
				require("tree_drag").attach(bufnr)
			end,
		},
		config = function(_, opts)
			require("nvim-tree").setup(opts)
			-- tab.sync.open builds a fresh tree window per tab at the configured
			-- width, discarding manual resizes. Persist them as the new width.
			vim.api.nvim_create_autocmd("WinResized", {
				group = vim.api.nvim_create_augroup("nvim-tree-resize", { clear = true }),
				callback = function()
					for _, win in ipairs(vim.v.event.windows) do
						if
							vim.api.nvim_win_is_valid(win)
							and vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "NvimTree"
						then
							require("nvim-tree.api").tree.resize({
								absolute = vim.api.nvim_win_get_width(win),
							})
						end
					end
				end,
			})
		end,
	},
}
