-- VSCode-style diff review in its own tab, live-refreshing as an agent
-- edits. \db branch + uncommitted vs origin default branch, \dv uncommitted
-- vs HEAD, \dl latest commit only (read-only snapshots, no LSP), \dh commit
-- history. In the view: t toggles inline/split, ]c/[c hunks, ]f/[f files,
-- gf opens the file in the previous tab, q closes, g? lists keymaps.

-- Everything the branch changes, committed or not: merge-base with the origin
-- default branch vs the working tree. Ending at the working tree keeps the
-- real file buffer in the diff, so LSP and edits work while reviewing.
local function codediff_vs_base()
	local base = require("lib.git").default_branch()
	if base then
		vim.cmd("CodeDiff origin/" .. base .. "...")
	end
end

-- mini.map integration for CodeDiff buffers, which gitsigns never attaches to.
-- Reads CodeDiff's own extmarks: inserted lines are green, removed lines red,
-- and lines carrying both yellow.
local function codediff_minimap_lines()
	local buf = require("mini.map").current.buf_data.source
	if not vim.api.nvim_buf_is_valid(buf) then
		return {}
	end

	local kinds = {}
	local function mark(line, kind)
		kinds[line] = kinds[line] and kinds[line] ~= kind and "change" or kind
	end

	for _, name in ipairs({ "codediff-highlight", "codediff-inline" }) do
		local ns = vim.api.nvim_get_namespaces()[name]
		if ns then
			local marks = vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })
			for _, m in ipairs(marks) do
				local row, d = m[2], m[4]
				if d.hl_group == "CodeDiffLineInsert" then
					for r = row, (d.end_row or row + 1) - 1 do
						mark(r + 1, "add")
					end
				elseif d.hl_group == "CodeDiffLineDelete" then
					for r = row, (d.end_row or row + 1) - 1 do
						mark(r + 1, "delete")
					end
				elseif d.virt_lines then
					-- Inline layout: removed lines are virtual, anchored to the line below.
					mark(row + 1, "delete")
				end
			end
		end
	end

	local groups = { add = "GitSignsAdd", change = "GitSignsChange", delete = "GitSignsDelete" }
	local res = {}
	for line, kind in pairs(kinds) do
		table.insert(res, { line = line, hl_group = groups[kind] })
	end
	return res
end

return {
	{
		"esmuellert/codediff.nvim",
		cmd = "CodeDiff",
		keys = {
			{ "<leader>db", codediff_vs_base, desc = "CodeDiff: branch vs base" },
			{ "<leader>dv", "<cmd>CodeDiff<cr>", desc = "CodeDiff: uncommitted" },
			{ "<leader>dl", "<cmd>CodeDiff HEAD~1 HEAD<cr>", desc = "CodeDiff: latest commit" },
			{ "<leader>dh", "<cmd>CodeDiff history<cr>", desc = "CodeDiff: commit history" },
		},
		-- Layout from the plugin opts below; the extra autocmds in `config` handle
		-- explorer double-click, nvim-tree hiding and line-number defaults.
		opts = {
			highlights = { char_insert = "DiffTextAdd", char_delete = "DiffTextDelete" },
			diff = {
				layout = "inline",
				highlight_added_deleted_files = true,
				-- Split view only: the inline renderer clears gutter signs.
				gutter_signs = { insert_text = "▎", delete_text = "▎" },
			},
			explorer = { view_mode = "tree", width = 30 },
		},
		config = function(_, opts)
			require("codediff").setup(opts)
			-- CodeDiff has no binary-file handling. vim.fn.readfile() encodes NUL
			-- bytes as "\n", and nvim_buf_set_lines rejects lines containing "\n",
			-- so diffing an image throws. Replace any binary side with a one-line
			-- placeholder so no raw bytes are drawn over the image render.
			local inputs = require("codediff.ui.refresh.inputs")
			local read_inputs = inputs.read
			inputs.read = function(session, event, previous, done)
				return read_inputs(session, event, previous, function(err, data)
					if data then
						for _, side in ipairs({ "original", "modified", "base" }) do
							for _, line in ipairs(data[side] or {}) do
								if line:find("[%z\n]") then
									data[side] = { "[binary file]" }
									break
								end
							end
						end
					end
					return done(err, data)
				end)
			end
			-- nvim-tree's tab.sync.open re-opens the tree on every TabEnter, which
			-- crowds out the CodeDiff explorer. These autocmds are created after
			-- nvim-tree's, so their scheduled callbacks run after its scheduled open.
			local codediff_tabs = {}
			local function hide_nvim_tree(tab)
				if not vim.api.nvim_tabpage_is_valid(tab) then
					return
				end
				for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
					if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "NvimTree" then
						vim.api.nvim_win_close(win, false)
					end
				end
			end
			-- CodeDiff's own <2-LeftMouse> handler skips folders; <CR> toggles them.
			local function map_explorer_double_click(tab)
				if not vim.api.nvim_tabpage_is_valid(tab) then
					return
				end
				for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
					local buf = vim.api.nvim_win_get_buf(win)
					if vim.bo[buf].filetype == "codediff-explorer" then
						vim.keymap.set(
							"n",
							"<2-LeftMouse>",
							"<CR>",
							{ buffer = buf, remap = true, nowait = true, silent = true }
						)
					end
				end
			end
			local group = vim.api.nvim_create_augroup("codediff", { clear = true })
			-- The nui explorer mounts with a *local* number=false, and nvim copies the
			-- current window's local window-option values into the *global* default
			-- whenever a new window is created (:help new-window). Splits made while the
			-- explorer is current — including the layout toggle recreating the diff
			-- views — would otherwise leave every later window without line numbers.
			-- Open and every layout-toggle recreate emit CodeDiffOpen, so resetting on
			-- these events covers every clobber point without a session-long global
			-- WinEnter autocmd.
			vim.api.nvim_create_autocmd("User", {
				group = group,
				pattern = { "CodeDiffOpen", "CodeDiffClose" },
				callback = function()
					vim.go.number = true
					vim.go.relativenumber = true
				end,
			})
			vim.api.nvim_create_autocmd("User", {
				group = group,
				pattern = "CodeDiffOpen",
				callback = function(args)
					codediff_tabs[args.data.tabpage] = true
					vim.schedule(function()
						hide_nvim_tree(args.data.tabpage)
						map_explorer_double_click(args.data.tabpage)
					end)
				end,
			})
			vim.api.nvim_create_autocmd("User", {
				group = group,
				pattern = "CodeDiffClose",
				callback = function(args)
					codediff_tabs[args.data.tabpage] = nil
				end,
			})
			-- layout.arrange() re-pins the explorer to config.options.explorer.width
			-- on every file switch, discarding manual resizes. Persist them there.
			vim.api.nvim_create_autocmd("WinResized", {
				group = group,
				callback = function()
					for _, win in ipairs(vim.v.event.windows) do
						if
							vim.api.nvim_win_is_valid(win)
							and vim.bo[vim.api.nvim_win_get_buf(win)].filetype
								== "codediff-explorer"
						then
							local explorer = require("codediff.config").options.explorer
							if explorer.position ~= "bottom" then
								explorer.width = vim.api.nvim_win_get_width(win)
							end
						end
					end
				end,
			})
			vim.api.nvim_create_autocmd("TabEnter", {
				group = group,
				callback = function()
					local tab = vim.api.nvim_get_current_tabpage()
					if codediff_tabs[tab] then
						vim.schedule(function()
							hide_nvim_tree(tab)
						end)
					end
				end,
			})

			-- mini.map normally tracks the current buffer, but CodeDiff swaps the
			-- diff buffer while focus stays in the explorer/history panel (and
			-- history uses virtual buffers mini.map ignores). Refresh it when
			-- CodeDiff finishes rendering or a diff tab is re-entered.
			local lifecycle = require("codediff.ui.lifecycle")
			local pending_minimap_refresh = {}
			local function schedule_minimap_refresh(tabpage)
				if pending_minimap_refresh[tabpage] then
					return
				end
				pending_minimap_refresh[tabpage] = true
				vim.schedule(function()
					pending_minimap_refresh[tabpage] = nil
					local minimap = package.loaded["mini.map"]
					if
						not minimap
						or vim.api.nvim_get_current_tabpage() ~= tabpage
						or not minimap.current.win_data[tabpage]
					then
						return
					end
					local session = lifecycle.get_session(tabpage)
					if not session or session.suspended then
						return
					end
					local cur = vim.api.nvim_get_current_win()
					local win
					if cur == session.modified_win or cur == session.original_win then
						win = cur
					else
						local panel = lifecycle.get_panel_view(tabpage)
						if not panel or cur ~= panel.winid then
							return
						end
						win = session.modified_win or session.original_win
					end
					if not win or not vim.api.nvim_win_is_valid(win) then
						return
					end
					if win == cur then
						minimap.refresh()
					else
						-- mini.map's updates run on vim.schedule and read the
						-- current buffer, so keep the diff window current across
						-- the wait without firing autocommands.
						vim.api.nvim_win_call(win, function()
							minimap.refresh()
							vim.wait(0)
						end)
					end
				end)
			end

			local refresh = require("codediff.ui.refresh")
			local ready = refresh.ready
			refresh.ready = function(tabpage)
				ready(tabpage)
				schedule_minimap_refresh(tabpage)
			end
			local view_render = require("codediff.ui.view.render")
			local update_render = view_render.update
			view_render.update = function(session, ...)
				update_render(session, ...)
				if session and session.tabpage then
					schedule_minimap_refresh(session.tabpage)
				end
			end
			vim.api.nvim_create_autocmd({ "WinEnter", "TabEnter" }, {
				group = group,
				callback = function()
					local tabpage = vim.api.nvim_get_current_tabpage()
					if lifecycle.get_session(tabpage) then
						schedule_minimap_refresh(tabpage)
					end
				end,
			})
			-- mini.map skips non-file buffers on view changes, so history's
			-- virtual diff buffers never update their scrollbar without this.
			vim.api.nvim_create_autocmd({ "CursorMoved", "WinScrolled" }, {
				group = group,
				callback = function()
					local tabpage = vim.api.nvim_get_current_tabpage()
					local session = lifecycle.get_session(tabpage)
					if not session or session.suspended then
						return
					end
					local win = vim.api.nvim_get_current_win()
					if win ~= session.modified_win and win ~= session.original_win then
						return
					end
					local buftype = vim.bo[vim.api.nvim_win_get_buf(win)].buftype
					if buftype == "" or buftype == "help" then
						return
					end
					vim.schedule(function()
						local minimap = package.loaded["mini.map"]
						if
							not minimap
							or vim.api.nvim_get_current_tabpage() ~= tabpage
							or vim.api.nvim_get_current_win() ~= win
							or not minimap.current.win_data[tabpage]
						then
							return
						end
						minimap.refresh(
							{},
							{ integrations = false, lines = false, scrollbar = true }
						)
					end)
				end,
			})
			vim.api.nvim_create_autocmd("User", {
				group = group,
				pattern = "CodeDiffVirtualFileLoaded",
				callback = function(args)
					local buf = args.data.buf
					-- One extra tick lets CodeDiff's render listener run before
					-- the minimap reads the buffer.
					vim.schedule(function()
						local tabpage = vim.api.nvim_get_current_tabpage()
						local session = lifecycle.get_session(tabpage)
						if
							session
							and (buf == session.original_bufnr or buf == session.modified_bufnr)
						then
							schedule_minimap_refresh(tabpage)
						end
					end)
				end,
			})
		end,
	},

	-- CodeDiff hooks for mini.map (base spec lives in plugins/mini-map.lua).
	{
		"echasnovski/mini.map",
		optional = true,
		init = function()
			local group = vim.api.nvim_create_augroup("codediff-minimap", { clear = true })
			vim.api.nvim_create_autocmd("User", {
				group = group,
				pattern = "CodeDiffOpen",
				callback = function(args)
					local tabpage = args.data.tabpage
					vim.schedule(function()
						if vim.api.nvim_get_current_tabpage() == tabpage then
							require("mini.map").open()
						end
					end)
				end,
			})
		end,
		opts = function(_, opts)
			opts.integrations = opts.integrations or {}
			table.insert(opts.integrations, codediff_minimap_lines)
		end,
	},
}
