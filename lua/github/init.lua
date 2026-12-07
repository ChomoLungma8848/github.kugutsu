-- Show the open GitHub issues of the repository of the active pane in Kugutsu's right sidebar.
local issues = require("github.issues")
local options = require("github.options")
local section = require("github.section")

local M = {}

local NAME = "github"

local OPTIONS = {
  -- Refresh interval in milliseconds, up to the maximum of kugutsu.timer
  interval = { default = 2 * 60 * 1000, max = 2147483647 },
  -- Number of issues shown
  max_issues = { default = 20, max = 1000 },
}

local sidebar = section.new({ id = NAME, title = "GitHub", fetch = issues.fetch })

--- Refresh now. Map it to a key in your init.lua.
function M.refresh()
  sidebar:refresh()
end

--- Hide or show the section. Map it to a key in your init.lua.
function M.toggle()
  sidebar:toggle()
end

--- Start refreshing. Calling it again replaces the previous options.
function M.setup(opts)
  section.check_api(NAME)
  sidebar:start(options.resolve(NAME, OPTIONS, opts))
end

return M
