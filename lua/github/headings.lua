-- Sidebar headings that fit the width of the sidebar. Nothing here is specific to GitHub.
local M = {}

-- Kugutsu wraps `text` items but cuts off a `heading` that is too long. The sidebar has a
-- fixed width, and about this many columns of small text fit in a card.
local COLUMNS = 30
local SEPARATOR = " · "

--- Columns of `text`, counting CJK characters and emoji as 2.
local function width(text)
  local columns = 0
  for _, code in utf8.codes(text) do
    columns = columns + (code >= 0x2E80 and 2 or 1)
  end
  return columns
end

--- Split `text` into its longest start that fits and the rest.
local function split(text)
  local columns = 0
  for position, code in utf8.codes(text) do
    columns = columns + width(utf8.char(code))
    if columns > COLUMNS then
      return text:sub(1, position - 1), text:sub(position)
    end
  end
  return text, ""
end

--- Headings with `parts` joined by " · ", on as few lines as fit.
function M.wrap(parts)
  local items = {}
  local line
  local function flush()
    if line then
      items[#items + 1] = { type = "heading", text = line }
      line = nil
    end
  end
  for _, part in ipairs(parts) do
    if line and width(line .. SEPARATOR .. part) <= COLUMNS then
      line = line .. SEPARATOR .. part
    else
      flush()
      local start, rest = split(part)
      while rest ~= "" do
        items[#items + 1] = { type = "heading", text = start }
        start, rest = split(rest)
      end
      line = start
    end
  end
  flush()
  return items
end

return M
