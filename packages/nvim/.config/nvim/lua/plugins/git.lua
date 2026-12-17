return {
	-- Git signs (replaces vim-gitgutter)
	{
		"lewis6991/gitsigns.nvim",
		event = { "BufReadPre", "BufNewFile" },
		opts = { current_line_blame = true },
	},

	-- Git commands (same as vim)
	{
		"tpope/vim-fugitive",
		-- G-prefix user commands (:GenCommit, :Gitsigns) make bare `:G` an
		-- ambiguous abbreviation (E464) until fugitive defines its exact `:G`,
		-- so typing it must itself load the plugin.
		cmd = { "G", "Git" },
		keys = { { "<leader>g", "<cmd>Git<cr>", desc = "Fugitive: status" } },
	},
}
