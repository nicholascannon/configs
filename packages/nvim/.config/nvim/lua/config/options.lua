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
-- Empty foldtext is nvim 0.10+'s native render: C-speed with treesitter
-- highlighting, replacing a per-byte get_captures_at_pos foldtext that
-- re-queried the syntax tree for every column on every redraw. Trade-off:
-- no line-count suffix on closed folds.
opt.foldtext = ""
opt.fillchars:append({
	foldopen = "\u{25BE}",
	foldclose = "\u{25B8}",
	foldsep = " ",
	foldinner = " ", -- blank instead of nesting-depth digits
})
