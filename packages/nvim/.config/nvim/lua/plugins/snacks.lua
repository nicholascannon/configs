-- snacks.nvim: fuzzy picker, image viewer (kitty graphics protocol), notifier,
-- indent guides + scope highlighting, word-reference highlighting, floating
-- input, bigfile/quickfile perf guards and gitbrowse. Module policy: only
-- modules listed in opts are enabled — snacks enables a module only when it
-- appears in opts, so unlisted modules stay off.
return {
	{
		"folke/snacks.nvim",
		-- Rex answers terminal-identification queries (CSI >q) as "rex", so
		-- snacks.image can never auto-detect Ghostty behind it and falls back to
		-- "terminal does not support the kitty graphics protocol". The old
		-- image.nvim config forced backend = "kitty" for the same reason.
		-- SNACKS_GHOSTTY is snacks' documented detection override; the actual
		-- terminal is always Ghostty (native or behind rex), which supports the
		-- kitty protocol with unicode placeholders.
		init = function()
			vim.fn.setenv("SNACKS_GHOSTTY", "1")
		end,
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
						-- rg is pinned: a broken fd shim earlier in PATH fails to spawn, and
						-- rg is the parity target anyway
						cmd = "rg",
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
			{
				"]]",
				function()
					Snacks.words.jump(vim.v.count1)
				end,
				silent = true,
				desc = "Next reference of word under cursor",
			},
			{
				"[[",
				function()
					Snacks.words.jump(-vim.v.count1)
				end,
				silent = true,
				desc = "Previous reference of word under cursor",
			},
			{
				"<leader>b",
				function()
					Snacks.gitbrowse()
				end,
				silent = true,
				desc = "Open file/line in browser",
			},
		},
		opts = {
			notifier = {},
			indent = {
				-- Scope highlighting animates by default (nvim >= 0.10); the pulsing
				-- line is distracting, so pin it static. Color lives in the theme as
				-- SnacksIndent/SnacksIndentScope.
				animate = { enabled = false },
			},
			input = {},
			bigfile = {},
			quickfile = {},
			words = {},
			gitbrowse = {},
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
		config = function(_, opts)
			require("snacks").setup(opts)
			-- Upstream bug (snacks#2605, closed by stale-bot): in reverse lists
			-- (the telescope preset) row2idx is not the inverse of idx2row once the
			-- list is scrolled (top > 1) — it returns height-row-top+2 instead of
			-- height-row+top, so mouse clicks select items offset by the scroll.
			-- Remove this patch when the fix lands upstream.
			local list = require("snacks.picker.core.list")
			assert(type(list.row2idx) == "function", "snacks row2idx moved; drop this patch")
			function list:row2idx(row)
				local ret = row + self.top - 1
				if not self.reverse then
					return ret
				end
				return self.state.height - row + self.top
			end
		end,
	},
}
