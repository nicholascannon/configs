local map = vim.keymap.set

-- Window navigation with hjkl
map("n", "<C-h>", "<C-w>h")
map("n", "<C-j>", "<C-w>j")
map("n", "<C-k>", "<C-w>k")
map("n", "<C-l>", "<C-w>l")

-- Keep cursor centered
map("n", "n", "nzzzv")
map("n", "N", "Nzzzv")
map("n", "J", "mzJ`z")

-- Undo break points
map("i", ",", ",<c-g>u")
map("i", ".", ".<c-g>u")
map("i", "!", "!<c-g>u")
map("i", "?", "?<c-g>u")

-- Move text (visual/insert/normal)
map("v", "J", ":m '>+1<CR>gv=gv", { silent = true })
map("v", "K", ":m '<-2<CR>gv=gv", { silent = true })
map("i", "<C-k>", "<esc>:m .-2<CR>==", { silent = true })
map("i", "<C-j>", "<esc>:m .+1<CR>==", { silent = true })
map("n", "<leader>j", ":m .+1<CR>==", { silent = true })
map("n", "<leader>k", ":m .-2<CR>==", { silent = true })

map("n", "<leader>pr", function()
	vim.system({ "gh", "pr", "view", "--web" }, { text = true }, function(result)
		if result.code ~= 0 then
			vim.schedule(function()
				vim.notify(vim.trim(result.stderr), vim.log.levels.WARN)
			end)
		end
	end)
end, { desc = "Open branch PR on GitHub" })

-- Single <Esc> must reach TUIs in the terminal (Claude Code, fzf), so leaving
-- terminal mode needs a double tap.
map("t", "<Esc><Esc>", [[<C-\><C-n>]])

local tab_snapshot, closed_tabs = {}, {}

-- TabClosed fires after the tab is gone, so the closed tab's file has to come
-- from a snapshot taken while it still existed.
local function snapshot_tabs()
	tab_snapshot = {}
	for i, tab in ipairs(vim.api.nvim_list_tabpages()) do
		local buf = vim.api.nvim_win_get_buf(vim.api.nvim_tabpage_get_win(tab))
		tab_snapshot[i] = vim.api.nvim_buf_get_name(buf)
	end
end

local tab_group = vim.api.nvim_create_augroup("config-tab-reopen", { clear = true })
vim.api.nvim_create_autocmd({ "BufEnter", "TabEnter", "TabNew" }, {
	group = tab_group,
	callback = snapshot_tabs,
})
vim.api.nvim_create_autocmd("TabClosed", {
	group = tab_group,
	callback = function(ev)
		local path = tab_snapshot[tonumber(ev.file)]
		if path and path ~= "" then
			table.insert(closed_tabs, path)
		end
		snapshot_tabs()
	end,
})

local function reopen_closed_tab()
	local path = table.remove(closed_tabs)
	if not path then
		return vim.notify("No closed tab to reopen")
	end
	vim.cmd.tabnew(vim.fn.fnameescape(path))
end

map("n", "<leader>t", "<cmd>tabnew<CR>", { desc = "new tab" })
map("n", "<leader>T", reopen_closed_tab, { desc = "reopen closed tab" })
map("n", "<leader>q", "<cmd>q<CR>", { desc = "close window/tab" })
map("n", [[<C-\>]], "<cmd>tab terminal<CR><cmd>startinsert<CR>", { desc = "terminal in new tab" })

for n = 1, 9 do
	map("n", "<leader>" .. n, n .. "gt", { desc = "go to tab " .. n })
end

local function yank_reference(first, last)
	local ref = vim.fn.expand("%:.") .. ":" .. first
	if last ~= first then
		ref = ref .. "-" .. last
	end
	vim.fn.setreg("+", ref)
	vim.notify("Yanked " .. ref)
end

map("n", "<leader>yr", function()
	local line = vim.fn.line(".")
	yank_reference(line, line)
end, { desc = "yank path:line reference" })

map("x", "<leader>yr", function()
	local a, b = vim.fn.line("v"), vim.fn.line(".")
	vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
	yank_reference(math.min(a, b), math.max(a, b))
end, { desc = "yank path:start-end reference" })

-- Toggle mouse (click/scroll vs terminal select)
local function toggle_mouse()
	if vim.o.mouse == "" then
		vim.o.mouse = "a"
		vim.notify("mouse on")
	else
		vim.o.mouse = ""
		vim.notify("mouse off")
	end
end
map("n", "mm", toggle_mouse)

-- Mouse wheel bypasses 'scrollbind' (only keyboard scroll commands trigger
-- it), so diff/scrollbound windows (e.g. diffview) drift apart when
-- scrolling with the wheel. Route the wheel through <C-e>/<C-y>, which do
-- respect scrollbind, 1 line per notch. Run in the window under the pointer
-- (not the focused one) to match the default wheel behaviour.
local function wheel_scroll(key)
	return function()
		local winid = vim.fn.getmousepos().winid
		if winid == 0 or not vim.api.nvim_win_is_valid(winid) then
			winid = vim.api.nvim_get_current_win()
		end
		vim.api.nvim_win_call(winid, function()
			vim.cmd("normal! " .. vim.keycode(key))
		end)
	end
end
map("n", "<ScrollWheelUp>", wheel_scroll("<C-y>"))
map("n", "<ScrollWheelDown>", wheel_scroll("<C-e>"))
