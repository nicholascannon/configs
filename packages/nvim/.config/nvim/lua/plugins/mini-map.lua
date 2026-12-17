return {
	-- Minimap of the whole buffer with a viewport indicator. Open by default
	-- (it follows the focused window, including CodeDiff panes); \mm toggles it.
	-- CodeDiff's integration and `init` refresh hooks extend this spec in
	-- plugins/codediff.lua (lazy.nvim does not merge `init` across fragments,
	-- so keep `init` unset here).
	{
		"echasnovski/mini.map",
		version = false,
		event = "VeryLazy",
		keys = {
			{
				"<leader>mm",
				function()
					require("mini.map").toggle()
				end,
				desc = "Toggle minimap",
			},
		},
		opts = function(_, opts)
			local minimap = require("mini.map")
			opts.integrations = opts.integrations or {}
			table.insert(opts.integrations, 1, minimap.gen_integration.gitsigns())
			opts.symbols = {
				encode = minimap.gen_encode_symbols.dot("4x2"),
				scroll_line = "▐",
				scroll_view = "┃",
			}
			opts.window = { width = 10, winblend = 35, show_integration_count = false }
		end,
		config = function(_, opts)
			local minimap = require("mini.map")
			minimap.setup(opts)
			minimap.open()
		end,
	},
}
