local M = {}

local opt = vim.opt
opt.termguicolors = true
opt.number = true
opt.relativenumber = true
opt.cursorline = true
opt.tabstop = 2
opt.shiftwidth = 2
opt.expandtab = true
opt.swapfile = false
opt.undofile = true
opt.autoread = true
opt.mouse = "a"
-- Mouse-drag enters Visual mode (not the terminal's native selection), so
-- macOS Cmd+C has nothing to copy. Use `y` after selecting instead — this
-- routes yanks/deletes to the system clipboard so `y` acts like a copy.
opt.clipboard = "unnamedplus"
opt.signcolumn = "yes"
opt.updatetime = 300
opt.writebackup = false
opt.title = true
opt.titlestring = "nvim %{fnamemodify(getcwd(), ':t')}"
-- Default is hor:6, which is far too fast for trackpad horizontal scrolling.
opt.mousescroll = "ver:1,hor:1"

-- Files can change on disk outside nvim (e.g. Claude Code editing them
-- directly). Check on refocus, buffer switch and leaving a terminal rather
-- than nvim's own write events. (Not CursorHold: it refires on every idle
-- pause and was resetting the cursor.)
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "TermLeave" }, {
	group = vim.api.nvim_create_augroup("config-checktime", { clear = true }),
	command = "checktime",
})

--------------------------------------------------------------------
-- Folding
--------------------------------------------------------------------
opt.foldmethod = "expr"
opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
opt.foldlevelstart = 99
opt.foldcolumn = "1"
opt.foldtext = "v:lua.require('config.options').foldtext()"
opt.fillchars:append({
	foldopen = "\u{25BE}",
	foldclose = "\u{25B8}",
	foldsep = " ",
	foldinner = " ", -- blank instead of nesting-depth digits
})

-- Closed fold shows its first line with treesitter colours, then a dimmed count.
function M.foldtext()
	local row = vim.v.foldstart - 1
	local line = vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1]:gsub("\t", " ")
	local chunks = {}
	for col = 0, #line - 1 do
		local captures = vim.treesitter.get_captures_at_pos(0, row, col)
		local highlight = #captures > 0 and "@" .. captures[#captures].capture or "Normal"
		local char = line:sub(col + 1, col + 1)
		local previous = chunks[#chunks]
		if previous and previous[2] == highlight then
			previous[1] = previous[1] .. char
		else
			table.insert(chunks, { char, highlight })
		end
	end
	local hiddenLines = vim.v.foldend - vim.v.foldstart + 1
	table.insert(chunks, { ("  \u{F0042} %d lines"):format(hiddenLines), "Comment" })
	return chunks
end

return M
