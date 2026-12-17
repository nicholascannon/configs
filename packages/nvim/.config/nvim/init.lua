-- Neovim config — native LSP, Treesitter, modern stack.

-- Leader (set before plugins so mappings register correctly)
vim.g.mapleader = "\\"
vim.g.maplocalleader = "\\"

-- Machine-local overrides (gitignored, per-machine — not committed).
-- Absent file is a no-op.
pcall(dofile, vim.fn.stdpath("config") .. "/local.lua")

require("config.options")
require("config.keymaps")

-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
	vim.fn.system({
		"git",
		"clone",
		"--filter=blob:none",
		"https://github.com/folke/lazy.nvim.git",
		"--branch=stable",
		lazypath,
	})
end
vim.opt.rtp:prepend(lazypath)

-- Theme — native colorscheme (colors/aero.lua), not a plugin. Ported from
-- the Zed theme at zed/.config/zed/themes/Aero.json; keep both in sync
-- manually. Set before lazy.setup so lualine reads it.
vim.cmd.colorscheme("aero")

require("lazy").setup({
	-- One-liner plugins live here; anything with real config gets a file in lua/plugins/.
	{ "tpope/vim-sleuth", event = { "BufReadPre", "BufNewFile" } },
	{ import = "plugins" },
}, {
	install = { colorscheme = { "aero" } },
	change_detection = { notify = false },
	performance = {
		rtp = {
			-- nvim-tree replaces netrw; the rest are archive/tutorial helpers
			-- this setup never uses. Opening .gz/.tar/.zip inside nvim no longer
			-- auto-decompresses — use zcat/tar in a terminal instead.
			disabled_plugins = {
				"netrwPlugin",
				"tarPlugin",
				"zipPlugin",
				"gzip",
				"tutor",
				"tohtml",
			},
		},
	},
})

-- Startup splash (lua/splash.lua) — set vim.g.splash_disabled to skip
require("splash").setup()
