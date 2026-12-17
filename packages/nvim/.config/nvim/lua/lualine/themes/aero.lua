-- Lualine looks for a theme named after vim.g.colors_name before falling back
-- to "auto", so this is picked up for the aero colorscheme.
local c = require("aero.palette")

local function mode(color)
  return {
    a = { bg = color, fg = c.bg, gui = "bold" },
    b = { bg = c.bg_elevated, fg = color },
    c = { bg = c.bg_dark, fg = c.fg },
  }
end

local command = mode(c.accent)

return {
  normal = mode(c.fg),
  insert = mode(c.string),
  visual = mode(c.keyword),
  replace = mode(c.constant),
  command = command,
  terminal = command,
  inactive = {
    a = { bg = c.bg_dark, fg = c.fg_muted },
    b = { bg = c.bg_dark, fg = c.fg_muted },
    c = { bg = c.bg_dark, fg = c.fg_muted },
  },
}
