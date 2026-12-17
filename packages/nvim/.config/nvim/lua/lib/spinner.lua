local M = {}

-- Command-line spinner shown while waiting on an async operation. Returns a closer.
function M.start(text)
	local frames = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
	local frame = 0
	local timer = vim.uv.new_timer()
	timer:start(
		0,
		80,
		vim.schedule_wrap(function()
			frame = (frame % #frames) + 1
			vim.api.nvim_echo({ { frames[frame] .. " " .. text } }, false, {})
		end)
	)
	return function()
		timer:stop()
		timer:close()
		vim.api.nvim_echo({ { "" } }, false, {})
	end
end

return M
