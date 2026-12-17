-- Statusline (replaces vim-airline)
return {
	{
		"nvim-lualine/lualine.nvim",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		config = function()
			local group = vim.api.nvim_create_augroup("lualine", { clear = true })
			-- Statusline highlights can't mix an icon fg with the tab's bg, so define
			-- a group per (icon color, tab bg) pair and switch back after the icon.
			local defined_icon_groups = {}
			-- A colorscheme change wipes custom groups, so they must be redefined.
			vim.api.nvim_create_autocmd("ColorScheme", {
				group = group,
				callback = function()
					defined_icon_groups = {}
				end,
			})
			local function colored_icon(icon, color, tab)
				local tab_hl = require("lualine.highlight").component_format_highlight(
					tab.highlights[tab.current and "active" or "inactive"]
				)
				local bg =
					vim.api.nvim_get_hl(0, { name = tab_hl:match("%%#(.-)#"), link = false }).bg
				local hl_name = ("LualineTabIcon_%s_%s"):format(color:sub(2), bg or "none")
				if not defined_icon_groups[hl_name] then
					vim.api.nvim_set_hl(0, hl_name, { fg = color, bg = bg })
					defined_icon_groups[hl_name] = true
				end
				return "%#" .. hl_name .. "#" .. icon .. tab_hl
			end
			local function tab_label(label, tab)
				local buf = vim.fn.tabpagebuflist(tab.tabnr)[vim.fn.tabpagewinnr(tab.tabnr)]
				local path = vim.api.nvim_buf_get_name(buf)
				local name = vim.fn.fnamemodify(path, ":t")
				local devicons = require("nvim-web-devicons")
				local icon, color = devicons.get_icon_color(
					name,
					vim.fn.fnamemodify(name, ":e"),
					{ default = true }
				)
				return colored_icon(icon, color, tab) .. " " .. label
			end
			-- Branch-wide diff stat, cached and refreshed asynchronously so the
			-- statusline redraw never waits on git.
			local branch_stat = { files = "", added = "", removed = "" }
			local stat_running = false
			local last_stat_run = 0
			local function refresh_branch_stat()
				-- Throttled so rapid buffer switching doesn't spawn a git process each time.
				if stat_running or vim.uv.now() - last_stat_run < 2000 then
					return
				end
				stat_running = true
				last_stat_run = vim.uv.now()
				require("lib.git").branch_stat(vim.fn.getcwd(), function(stat)
					stat_running = false
					if not vim.deep_equal(stat, branch_stat) then
						branch_stat = stat
						require("lualine").refresh()
					end
				end)
			end
			vim.api.nvim_create_autocmd(
				-- No BufEnter: git state only changes on write/focus/dir change,
				-- and buffer hops would spawn git processes every 2 s for nothing.
				{ "VimEnter", "BufWritePost", "FocusGained", "DirChanged", "TermClose" },
				{ group = group, callback = refresh_branch_stat }
			)
			local function stat_component(field, hl_group)
				return {
					function()
						return branch_stat[field]
					end,
					cond = function()
						return branch_stat[field] ~= ""
					end,
					color = hl_group and function()
						local fg = vim.api.nvim_get_hl(0, { name = hl_group, link = false }).fg
						return { fg = fg and ("#%06x"):format(fg) }
					end,
					separator = { left = "", right = "" },
					padding = { left = 0, right = 1 },
				}
			end
			require("lualine").setup({
				options = {
					theme = require("themes.aero.lualine"),
					globalstatus = true,
					always_show_tabline = false,
				},
				-- path = 1: relative to cwd, so the statusline shows where a file
				-- lives without the full absolute path eating the whole bar.
				sections = {
					lualine_a = {
						{
							function()
								return "󰙅"
							end,
							padding = { left = 1, right = 0 },
							on_click = function()
								vim.cmd("NvimTreeToggle")
							end,
						},
						"mode",
					},
					lualine_c = { { "filename", path = 1 } },
					lualine_b = { "branch" },
					lualine_x = {
						stat_component("files"),
						stat_component("added", "GitSignsAdd"),
						stat_component("removed", "GitSignsDelete"),
						"diagnostics",
						"encoding",
						"fileformat",
						"filetype",
					},
				},
				tabline = {
					lualine_a = {
						{
							"tabs",
							mode = 2,
							path = 1,
							section_separators = { left = "", right = "" },
							component_separators = { left = "", right = "" },
							fmt = tab_label,
							-- lualine counts the icon's highlight markup (~70 chars per tab) as
							-- visible width, so widen the limit to match.
							max_length = function()
								return vim.o.columns + vim.fn.tabpagenr("$") * 70
							end,
							tab_max_length = 30,
						},
					},
					lualine_z = {
						{
							function()
								return "󰅖"
							end,
							padding = { left = 1, right = 1 },
							section_separators = { left = "", right = "" },
							component_separators = { left = "", right = "" },
							on_click = function()
								-- E784 on the last tab; the button is a no-op there.
								pcall(vim.cmd, "tabclose")
							end,
						},
					},
				},
			})
		end,
	},
}
