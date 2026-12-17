-- Lualine theme for the Aero colorscheme.
local c = require("themes.aero.palette")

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
