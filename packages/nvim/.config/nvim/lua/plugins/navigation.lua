return {
	-- File explorer (replaces NERDTree)
	{
		"nvim-tree/nvim-tree.lua",
		cmd = { "NvimTreeToggle", "NvimTreeOpen", "NvimTreeFocus", "NvimTreeFindFileToggle" },
		keys = { { "<C-n>", "<cmd>NvimTreeToggle<CR>", silent = true, desc = "Toggle file tree" } },
		dependencies = { "nvim-tree/nvim-web-devicons" },
		opts = {
			-- Show everything: dotfiles + gitignored (so superpowers docs under a
			-- gitignored docs/ are visible). git status icons stay on.
			filters = { dotfiles = false, git_ignored = false },
			update_focused_file = { enable = true },
			-- Tree persists across tabs like a VSCode/Zed sidebar instead of being
			-- scoped to the tab it was opened in.
			tab = { sync = { open = true, close = true } },
			on_attach = function(bufnr)
				require("nvim-tree.api").config.mappings.default_on_attach(bufnr)
				require("tree_drag").attach(bufnr)
			end,
		},
		config = function(_, opts)
			require("nvim-tree").setup(opts)
			-- tab.sync.open builds a fresh tree window per tab at the configured
			-- width, discarding manual resizes. Persist them as the new width.
			vim.api.nvim_create_autocmd("WinResized", {
				group = vim.api.nvim_create_augroup("nvim-tree-resize", { clear = true }),
				callback = function()
					for _, win in ipairs(vim.v.event.windows) do
						if
							vim.api.nvim_win_is_valid(win)
							and vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "NvimTree"
						then
							require("nvim-tree.api").tree.resize({ absolute = vim.api.nvim_win_get_width(win) })
						end
					end
				end,
			})
		end,
	},

	-- Fuzzy finder (replaces fzf.vim)
	{
		"nvim-telescope/telescope.nvim",
		-- Track master, not the 0.1.x tag: 0.1.x's previewer calls nvim-treesitter
		-- master APIs (ft_to_lang) removed in the main-branch rewrite. master uses
		-- native vim.treesitter instead.
		branch = "master",
		cmd = "Telescope",
		keys = {
			-- <C-p> file finder (replaces fzf GFiles).
			{
				"<C-p>",
				function()
					require("telescope.builtin").find_files()
				end,
				silent = true,
				desc = "Find files",
			},
			-- <leader>s live grep (replaces :Ag).
			{
				"<leader>s",
				function()
					require("telescope.builtin").live_grep({
						additional_args = { "--hidden" },
					})
				end,
				silent = true,
				desc = "Live grep",
			},
		},
		dependencies = {
			"nvim-lua/plenary.nvim",
			{ "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
		},
		config = function()
			local telescope = require("telescope")

			local find_command = { "rg", "--files", "--hidden", "--glob", "!.git/**" }

			local previewers = require("telescope.previewers")
			local image_extensions =
				{ png = true, jpg = true, jpeg = true, gif = true, webp = true, bmp = true, avif = true, heic = true }
			local preview_image
			local preview_token = 0

			local function clear_preview_image()
				preview_token = preview_token + 1
				if preview_image then
					preview_image:clear()
					preview_image = nil
				end
			end

			-- Telescope's default maker prints "Binary cannot be previewed" for images;
			-- draw them with image.nvim instead. The token drops renders that were
			-- scheduled for a selection the user has already moved past.
			local function buffer_previewer_maker(filepath, bufnr, opts)
				clear_preview_image()
				if not image_extensions[vim.fn.fnamemodify(filepath, ":e"):lower()] then
					return previewers.buffer_previewer_maker(filepath, bufnr, opts)
				end
				local token = preview_token
				vim.schedule(function()
					if token ~= preview_token or not vim.api.nvim_win_is_valid(opts.winid) then
						return
					end
					preview_image = require("image").from_file(filepath, { window = opts.winid, buffer = bufnr })
					if preview_image then
						preview_image:render()
					end
				end)
			end

			local group = vim.api.nvim_create_augroup("telescope-image-preview", { clear = true })
			vim.api.nvim_create_autocmd("FileType", {
				group = group,
				pattern = "TelescopePrompt",
				callback = function(args)
					vim.api.nvim_create_autocmd("BufWinLeave", {
						group = group,
						buffer = args.buf,
						callback = clear_preview_image,
					})
				end,
			})

			telescope.setup({
				defaults = { buffer_previewer_maker = buffer_previewer_maker },
				pickers = {
					find_files = { find_command = find_command },
				},
			})
			pcall(telescope.load_extension, "fzf")
		end,
	},
}
