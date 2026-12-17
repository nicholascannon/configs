-- Drag a file from nvim-tree onto a window to open it there. Dropping near
-- an edge splits the window on that side; dropping in the middle replaces
-- its buffer. While dragging, a tinted overlay previews where it will land.
local M = {}

local EDGE_FRACTION = 0.25

local dragged_path = nil
local overlay_win = nil
local press_pos = nil

-- Forward-declared so the file reads top-down: attach first, helpers below.
local drop_target, show_overlay, hide_overlay, passthrough

-- Recorded globally rather than with a buffer-local <LeftMouse> mapping: a
-- click that moves focus into the tree arrives while another buffer is
-- current, so a tree mapping would miss it.
local LEFT_MOUSE = vim.keycode("<LeftMouse>")
vim.on_key(function(key)
	if key == LEFT_MOUSE then
		press_pos = vim.fn.getmousepos()
	end
end, vim.api.nvim_create_namespace("tree_drag"))

function M.attach(bufnr)
	-- The press that starts a drag has already moved the cursor onto the node.
	-- Mouse events stay routed to the window the press started in, so every
	-- drag and the release land on this buffer's mappings even over another
	-- window.
	vim.keymap.set("n", "<LeftDrag>", function()
		if not dragged_path then
			local node = require("nvim-tree.api").tree.get_node_under_cursor()
			local is_file = node and node.type ~= "directory" and not node.nodes
			local pressed_on_name = false
			if is_file and press_pos and press_pos.winid == vim.api.nvim_get_current_win() then
				local line = vim.api.nvim_buf_get_lines(
					bufnr,
					press_pos.line - 1,
					press_pos.line,
					false
				)[1] or ""
				local name_start, name_end = line:find(node.name, 1, true)
				pressed_on_name = name_start ~= nil
					and press_pos.column >= name_start
					and press_pos.column <= name_end
			end
			-- Anything else, such as dragging the separator to resize the
			-- tree, keeps Neovim's default drag behaviour.
			if not pressed_on_name then
				passthrough("<LeftDrag>")
				return
			end
			dragged_path = node.absolute_path
		end

		local win, zone = drop_target()
		if win then
			show_overlay(win, zone)
		else
			hide_overlay()
		end
	end, { buffer = bufnr, desc = "nvim-tree: drag file" })

	vim.keymap.set("n", "<LeftRelease>", function()
		local path = dragged_path
		dragged_path = nil
		hide_overlay()
		if not path then
			passthrough("<LeftRelease>")
			return
		end

		local win, zone = drop_target()
		if not win then
			return
		end
		local open_command = {
			left = "leftabove vsplit",
			right = "rightbelow vsplit",
			top = "leftabove split",
			bottom = "rightbelow split",
			center = "edit",
		}
		vim.api.nvim_set_current_win(win)
		vim.cmd(open_command[zone] .. " " .. vim.fn.fnameescape(path))
	end, { buffer = bufnr, desc = "nvim-tree: drop file into window" })
end

-- Returns the window under the mouse and the zone of it the mouse is in
-- ("left", "right", "top", "bottom" or "center"), or nil when the mouse is
-- not over a window a file can be dropped into.
function drop_target()
	local pos = vim.fn.getmousepos()
	local win = pos.winid
	if
		win == 0
		or vim.api.nvim_win_get_config(win).relative ~= ""
		or vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "NvimTree"
	then
		return nil
	end

	local x = (pos.wincol - 0.5) / vim.api.nvim_win_get_width(win)
	local y = (pos.winrow - 0.5) / vim.api.nvim_win_get_height(win)
	local edge_distances = { left = x, right = 1 - x, top = y, bottom = 1 - y }
	local zone, nearest = "center", EDGE_FRACTION
	for edge, distance in pairs(edge_distances) do
		if distance < nearest then
			zone, nearest = edge, distance
		end
	end
	return win, zone
end

function show_overlay(win, zone)
	local width = vim.api.nvim_win_get_width(win)
	local height = vim.api.nvim_win_get_height(win)
	local half_width, half_height = math.ceil(width / 2), math.ceil(height / 2)
	local regions = {
		left = { row = 0, col = 0, width = half_width, height = height },
		right = { row = 0, col = width - half_width, width = half_width, height = height },
		top = { row = 0, col = 0, width = width, height = half_height },
		bottom = { row = height - half_height, col = 0, width = width, height = half_height },
		center = { row = 0, col = 0, width = width, height = height },
	}
	-- mouse = false lets drag events pass through the overlay, so
	-- getmousepos() keeps reporting the window underneath it.
	local config = vim.tbl_extend("force", regions[zone], {
		relative = "win",
		win = win,
		focusable = false,
		mouse = false,
		style = "minimal",
		zindex = 250,
	})

	if overlay_win and vim.api.nvim_win_is_valid(overlay_win) then
		vim.api.nvim_win_set_config(overlay_win, config)
		return
	end
	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].bufhidden = "wipe"
	overlay_win = vim.api.nvim_open_win(buf, false, config)
	vim.wo[overlay_win].winhighlight = "Normal:Visual"
	vim.wo[overlay_win].winblend = 50
end

function hide_overlay()
	if overlay_win and vim.api.nvim_win_is_valid(overlay_win) then
		vim.api.nvim_win_close(overlay_win, true)
	end
	overlay_win = nil
end

-- Feeds the mouse key back unmapped, so Neovim runs its default handler at
-- the position of the event that triggered the mapping.
function passthrough(key)
	vim.api.nvim_feedkeys(vim.keycode(key), "ni", false)
end

return M
