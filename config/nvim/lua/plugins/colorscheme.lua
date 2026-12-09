-- Only the selected colourscheme plugin is installed and loaded.
local theme = require("config.theme")

return { theme.themes[theme.name].plugin }
