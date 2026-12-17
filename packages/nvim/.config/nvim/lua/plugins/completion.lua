return {
	-- Completion (replaces coc pum). Pinned to v1: v2 is pre-release with
	-- breaking changes. v1 releases ship a prebuilt fuzzy-matcher binary, so no
	-- Rust toolchain is needed.
	{
		"saghen/blink.cmp",
		version = "1.*",
		-- BufReadPre/BufNewFile (not just InsertEnter): blink registers its
		-- completion capabilities via vim.lsp.config("*") when it loads, which
		-- must happen before LSP clients start at the first file's FileType.
		event = { "BufReadPre", "BufNewFile", "InsertEnter" },
		opts = {
			-- Navigate the LSP menu with arrows; <CR> confirms only an explicitly
			-- selected item. <Tab> is left unbound so Copilot (when enabled) can use
			-- it to accept ghost text.
			keymap = {
				preset = "none",
				["<Down>"] = { "select_next", "fallback" },
				["<Up>"] = { "select_prev", "fallback" },
				["<C-n>"] = { "select_next", "fallback" },
				["<C-p>"] = { "select_prev", "fallback" },
				["<C-y>"] = { "select_and_accept", "fallback" },
				["<C-e>"] = { "cancel", "fallback" },
				["<CR>"] = { "accept", "fallback" },
			},
			completion = { list = { selection = { preselect = false } } },
			sources = { default = { "lsp", "path", "buffer" } },
			cmdline = { enabled = false },
		},
	},
}
