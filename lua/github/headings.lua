-- Sidebar headings that fit the width of the sidebar. Nothing here is specific to GitHub.
local M = {}

-- Kugutsu wraps `text` items but cuts off a `heading` that is too long. The sidebar has a
-- fixed width, and about this many columns of small text fit in a card and outside of it.
M.CARD_COLUMNS = 30
M.SECTION_COLUMNS = 34

local SEPARATOR = " · "

--- Columns of `text`, counting CJK characters and emoji as 2. The font is proportional, so
--- capitals and other wide letters count as 1.5.
local function width(text)
  local columns = 0
  for _, code in utf8.codes(text) do
    if code >= 0x2E80 then
      columns = columns + 2
    elseif code < 0x80 and string.char(code):find("[A-Zmw@%%]") then
      columns = columns + 1.5
    else
      columns = columns + 1
    end
  end
  return columns
end

--- Split `text` into its longest start that fits in `max` columns and the rest.
local function split(text, max)
  local columns = 0
  for position, code in utf8.codes(text) do
    columns = columns + width(utf8.char(code))
    if columns > max then
      return text:sub(1, position - 1), text:sub(position)
    end
  end
  return text, ""
end

--- Headings with `parts` joined by " · ", on as few lines as fit in `max` columns.
function M.wrap(parts, max)
  local items = {}
  local line
  local function flush()
    if line then
      items[#items + 1] = { type = "heading", text = line }
      line = nil
    end
  end
  for _, part in ipairs(parts) do
    if line and width(line .. SEPARATOR .. part) <= max then
      line = line .. SEPARATOR .. part
    else
      flush()
      local start, rest = split(part, max)
      while rest ~= "" do
        items[#items + 1] = { type = "heading", text = start }
        start, rest = split(rest, max)
      end
      line = start
    end
  end
  flush()
  return items
end

return M
