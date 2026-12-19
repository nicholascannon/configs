-- snacks.nvim: fuzzy picker + image viewer (kitty graphics protocol). Module
-- policy: only `picker` and `image` are opted into — snacks enables a module
-- only when it appears in opts, so unlisted modules stay off.
return {
	{
		"folke/snacks.nvim",
		-- Headless runs (the smoke test) have no terminal for the image module
		-- to query, which errors. Nothing here is exercisable headless anyway.
		cond = function()
			return #vim.api.nvim_list_uis() > 0
		end,
		-- Not lazy: nvim evaluates BufReadCmd before firing BufReadPre, so lazy
		-- loading loses the hijack race for `nvim foo.png` — the BufReadCmd
		-- autocmds snacks.image registers at setup must already exist when the
		-- startup buffer is read. cond still keeps headless runs unloaded.
		lazy = false,
		keys = {
			{
				"<C-p>",
				function()
					Snacks.picker.files({
						cmd = "rg", -- a broken fd shim earlier in PATH fails to spawn;
						-- rg is also the parity target
						hidden = true,
						ignored = false,
						exclude = { ".git" },
					})
				end,
				silent = true,
				desc = "Find files",
			},
			{
				"<leader>s",
				function()
					Snacks.picker.grep({ hidden = true, ignored = false, exclude = { ".git" } })
				end,
				silent = true,
				desc = "Live grep",
			},
		},
		opts = {
			picker = {
				-- Matches the old telescope layout: list + input left, preview right.
				layout = { preset = "telescope" },
				-- Telescope never handled vim.ui.select; keep it that way.
				ui_select = false,
			},
			image = {
				doc = { enabled = false }, -- markview keeps sole ownership of markdown
			},
		},
	},
}
