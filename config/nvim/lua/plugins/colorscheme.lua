-- Both colourschemes stay installed so switching themes never needs a
-- re-download; only the selected one is loaded.
local theme = require("config.theme")

local specs = {}
for name, t in pairs(theme.themes) do
  if name == theme.name then
    specs[#specs + 1] = t.plugin
  else
    specs[#specs + 1] = { t.plugin[1], name = t.plugin.name, lazy = true }
  end
end
return specs
