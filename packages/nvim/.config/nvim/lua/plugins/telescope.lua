-- Fuzzy finder (replaces fzf.vim)
return {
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
						additional_args = { "--hidden", "--glob", "!.git/**" },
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
			local image_extensions = {
				png = true,
				jpg = true,
				jpeg = true,
				gif = true,
				webp = true,
				bmp = true,
				avif = true,
				heic = true,
			}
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
					preview_image = require("image").from_file(
						filepath,
						{ window = opts.winid, buffer = bufnr }
					)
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
