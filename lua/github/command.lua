-- Runs a command that prints JSON in a directory. Nothing here is specific to GitHub.
local M = {}

-- kugutsu.system has no working directory option, so a shell changes it. LC_ALL=C keeps
-- messages that are matched by their text in English.
local IN_DIRECTORY = 'cd -- "$1" && shift && export LC_ALL=C && exec "$@"'

--- Short reason why a command failed: the first line of stderr or the exit code.
local function failure(result)
  local line = result.stderr:match("[^\n]*%S[^\n]*")
  if line then
    return line:match("^%s*(.-)%s*$")
  elseif result.code then
    return "exit code " .. result.code
  end
  return "killed by a signal"
end

--- Run `cmd` in `dir` and call `on_value` with its decoded output. Otherwise call `done`
--- (see section.lua) with a message if `explain(result)` returns one, or with an error.
--- An error raised by `on_value` means that the output has an unexpected shape.
function M.json(dir, cmd, explain, done, on_value)
  local full = { "sh", "-c", IN_DIRECTORY, "sh", dir, table.unpack(cmd) }
  kugutsu.system(full, function(result)
    if result.code ~= 0 then
      local message = explain(result)
      done(message and { message = message } or { error = failure(result) })
      return
    end
    local ok = pcall(function()
      on_value(kugutsu.json.decode(result.stdout))
    end)
    if not ok then
      done({ error = "unexpected output of " .. cmd[1] })
    end
  end)
end

return M
