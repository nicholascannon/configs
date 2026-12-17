return {
	-- In-buffer markdown rendering (headers, bold, lists, code blocks) — no
	-- browser needed. \mr toggles it on the current buffer.
	{
		"OXY2DEV/markview.nvim",
		lazy = false, -- plugin lazy-loads itself; upstream advises against lazy.nvim's ft/event
		dependencies = { "nvim-tree/nvim-web-devicons" },
		keys = {
			{ "<leader>mr", "<cmd>Markview Toggle<cr>", desc = "Toggle markdown render" },
		},
		init = function()
			-- markview degrades table rendering when 'wrap' is on (upstream marks
			-- it "BUG, wrap breaks table rendering"), which left wide tables raw.
			-- Wide tables and the odd long paragraph scroll horizontally instead.
			vim.api.nvim_create_autocmd("FileType", {
				group = vim.api.nvim_create_augroup("markview-markdown", { clear = true }),
				pattern = "markdown",
				callback = function()
					vim.opt_local.wrap = false
				end,
			})
		end,
		opts = {
			preview = {
				filetypes = { "markdown" },
				icon_provider = "devicons",
				-- Keep rendering through visual modes (so drag-selecting doesn't drop
				-- to raw markdown); raw in insert. No hybrid_modes, so the cursor
				-- line stays rendered too.
				modes = { "n", "no", "c", "v", "V", "\22" },
				hybrid_modes = {},
				-- Above this (default 1000) markview only renders a window around the
				-- cursor and re-renders after a 150ms debounce while scrolling, so new
				-- sections pop in late. Below it the whole buffer is rendered once and
				-- scrolling never triggers a redraw.
				max_buf_lines = 10000,
			},
		},
	},

	-- Image display via the kitty graphics protocol (Ghostty). Renders image
	-- files opened as buffers; markdown integration is off so markview keeps
	-- sole ownership of markdown rendering.
	{
		"3rd/image.nvim",
		build = false, -- magick_cli processor shells out to ImageMagick, no luarocks needed
		-- cond: headless nvim (the smoke test) has no terminal to query, which
		-- errors. BufReadPre rather than VeryLazy: the hijack autocmds that render
		-- a directly opened image (`nvim foo.png`) are registered at load and must
		-- exist before the startup buffer's BufWinEnter fires.
		cond = function()
			return #vim.api.nvim_list_uis() > 0
		end,
		event = { "BufReadPre", "BufNewFile" },
		opts = {
			backend = "kitty",
			processor = "magick_cli",
			integrations = { markdown = { enabled = false } },
			-- Default 50 shrinks images to half the window height.
			max_height_window_percentage = 100,
		},
		config = function(_, opts)
			require("image").setup(opts)
			-- image.nvim's header parser only understands lossy "VP8 " webp. For
			-- VP8X/VP8L files it returns garbage (e.g. 6144x2), which collapses the
			-- image to one row tall. Parse those chunks properly.
			-- Slash form: image.nvim requires it that way, and package.loaded keys differ.
			local dimensions = require("image/utils/dimensions")
			local get_dimensions = dimensions.get_dimensions
			dimensions.get_dimensions = function(path)
				local file = io.open(path, "rb")
				local header = file and file:read(30)
				if file then
					file:close()
				end
				if not header or #header < 30 or header:sub(1, 4) ~= "RIFF" or header:sub(9, 12) ~= "WEBP" then
					return get_dimensions(path)
				end
				local b = { header:byte(1, 30) }
				local chunk = header:sub(13, 16)
				if chunk == "VP8X" then
					return {
						width = 1 + b[25] + b[26] * 256 + b[27] * 65536,
						height = 1 + b[28] + b[29] * 256 + b[30] * 65536,
					}
				elseif chunk == "VP8L" then
					local bits = b[22] + b[23] * 256 + b[24] * 65536 + b[25] * 16777216
					return { width = 1 + bit.band(bits, 0x3FFF), height = 1 + bit.band(bit.rshift(bits, 14), 0x3FFF) }
				end
				return get_dimensions(path)
			end
		end,
	},

	-- Statusline (replaces vim-airline)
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
				local bg = vim.api.nvim_get_hl(0, { name = tab_hl:match("%%#(.-)#"), link = false }).bg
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
				local icon, color = devicons.get_icon_color(name, vim.fn.fnamemodify(name, ":e"), { default = true })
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
				require("config.git").branch_stat(vim.fn.getcwd(), function(stat)
					stat_running = false
					if not vim.deep_equal(stat, branch_stat) then
						branch_stat = stat
						require("lualine").refresh()
					end
				end)
			end
			vim.api.nvim_create_autocmd(
				{ "VimEnter", "BufEnter", "BufWritePost", "FocusGained", "DirChanged", "TermClose" },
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
					theme = "aero",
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

	-- Minimap of the whole buffer with a viewport indicator. Open by default
	-- (it follows the focused window, including CodeDiff panes); \mm toggles it.
	-- CodeDiff's integration and refresh hooks extend this spec in plugins/git.lua.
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

	-- Tab-size detection (same as vim)
	{ "tpope/vim-sleuth", event = { "BufReadPre", "BufNewFile" } },
}
