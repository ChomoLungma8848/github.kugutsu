-- The open issues of a GitHub repository, read with gh.
local command = require("github.command")
local headings = require("github.headings")

local M = {}

--- Message for the failures of gh that the user can act on, or nil.
local function explain(result)
  local function says(text)
    return result.stderr:find(text, 1, true) ~= nil
  end
  if result.code == 127 then
    return "gh is not installed"
  elseif result.code == 4 or says("HTTP 401") then
    return "gh is not logged in. Run: gh auth login"
  elseif
    says("not a git repository")
    or says("no git remotes found")
    or says("none of the git remotes configured for this repository point to a known GitHub host")
  then
    return "Not a GitHub repository"
  end
end

local function full_name(repository)
  return repository.owner.login .. "/" .. repository.name
end

--- A card with the title in the normal text color and the rest in small, dimmed headings.
local function card(issue, repository)
  local details = { "#" .. issue.number }
  for _, pull in ipairs(issue.closedByPullRequestsReferences) do
    local name = full_name(pull.repository)
    details[#details + 1] = "PR " .. (name == repository and "" or name) .. "#" .. pull.number
  end
  for _, label in ipairs(issue.labels) do
    details[#details + 1] = label.name
  end
  for _, assignee in ipairs(issue.assignees) do
    details[#details + 1] = "@" .. assignee.login
  end
  local items = headings.wrap(details, headings.CARD_COLUMNS)
  table.insert(items, 1, { type = "text", text = issue.title })
  return { type = "card", items = items }
end

local function render(issues, repository, max)
  local items = headings.wrap({ repository }, headings.SECTION_COLUMNS)
  for i = 1, math.min(#issues, max) do
    items[#items + 1] = card(issues[i], repository)
  end
  if #issues == 0 then
    items[#items + 1] = { type = "text", text = "No open issues" }
  elseif #issues > max then
    items[#items + 1] = { type = "text", text = string.format("Only the newest %d are shown", max) }
  end
  return items
end

--- `fetch` of section.lua. Issues of a fork are those of its parent.
function M.fetch(dir, opts, done)
  local view = { "gh", "repo", "view", "--json", "nameWithOwner,isFork,parent,url" }
  command.json(dir, view, explain, done, function(repo)
    local repository = repo.isFork and full_name(repo.parent) or repo.nameWithOwner
    local host = repo.url:match("^https?://([^/]+)/")
    local list = {
      "gh",
      "issue",
      "list",
      "-R",
      host .. "/" .. repository,
      "--state",
      "open",
      -- One more than shown, to know whether there are more. gh lists the newest first
      "--limit",
      tostring(opts.max_issues + 1),
      "--json",
      "number,title,labels,assignees,closedByPullRequestsReferences",
    }
    command.json(dir, list, explain, done, function(issues)
      local items = render(issues, repository, opts.max_issues)
      done({ items = items })
    end)
  end)
end

return M
