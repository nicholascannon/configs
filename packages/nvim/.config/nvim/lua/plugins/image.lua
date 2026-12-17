-- Image display via the kitty graphics protocol (Ghostty). Renders image
-- files opened as buffers; markdown integration is off so markview keeps
-- sole ownership of markdown rendering.
return {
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
				if
					not header
					or #header < 30
					or header:sub(1, 4) ~= "RIFF"
					or header:sub(9, 12) ~= "WEBP"
				then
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
					return {
						width = 1 + bit.band(bits, 0x3FFF),
						height = 1 + bit.band(bit.rshift(bits, 14), 0x3FFF),
					}
				end
				return get_dimensions(path)
			end
		end,
	},
}
