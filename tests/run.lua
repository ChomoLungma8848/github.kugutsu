-- Tests for lua/github with a fake `kugutsu` global. Run from the repository root:
--   lua tests/run.lua
package.path = "./lua/?.lua;./lua/?/init.lua;./tests/?.lua;" .. package.path

local fake_kugutsu = require("fake_kugutsu")

-- Test runner --------------------------------------------------------------

local failures, count = 0, 0
local function test(name, fn)
  count = count + 1
  local ok, err = pcall(fn)
  if ok then
    print("ok   " .. name)
  else
    failures = failures + 1
    print("FAIL " .. name .. "\n     " .. tostring(err))
  end
end

local function eq(actual, expected)
  if actual ~= expected then
    error(string.format("expected %q, got %q", tostring(expected), tostring(actual)), 2)
  end
end

local function raises(fn, pattern)
  local ok, err = pcall(fn)
  if ok then
    error("expected an error", 2)
  end
  if not tostring(err):find(pattern, 1, true) then
    error(string.format("expected error containing %q, got %q", pattern, tostring(err)), 2)
  end
end

-- Fixtures and helpers -----------------------------------------------------

local INTERVAL = 2 * 60 * 1000
local WATCH = 2000

local fake

--- A fresh plugin on a fresh fake. `opts` is passed to setup, and the first refresh starts.
local function start(opts)
  fake = fake_kugutsu.install()
  for name in pairs(package.loaded) do
    if name == "github" or name:find("^github%.") then
      package.loaded[name] = nil
    end
  end
  local github = require("github")
  github.setup(opts)
  fake.fire(1)
  return github
end

local function command()
  return table.concat(fake.commands[#fake.commands].cmd, " ")
end

local function shown()
  return fake.text("github")
end

local function repo(owner, name, parent)
  return {
    nameWithOwner = owner .. "/" .. name,
    url = "https://github.com/" .. owner .. "/" .. name,
    isFork = parent ~= nil,
    parent = parent and { name = name, owner = { login = parent } } or kugutsu.json.null,
  }
end

local function issue(number, title, fields)
  local result = {
    number = number,
    title = title,
    labels = {},
    assignees = {},
    closedByPullRequestsReferences = {},
  }
  for key, value in pairs(fields or {}) do
    result[key] = value
  end
  return result
end

local function pull(number, owner, name)
  return { number = number, repository = { name = name, owner = { login = owner } } }
end

--- Answer both commands of a refresh.
local function answer(issues)
  fake.succeed(repo("me", "app"))
  fake.succeed(issues)
end

-- Issues -------------------------------------------------------------------

test("lists the issues of the repository of the active pane", function()
  start()
  eq(fake.commands[1].cmd[1], "sh")
  eq(fake.commands[1].cmd[5], "/repo")
  assert(command():find("gh repo view --json nameWithOwner,isFork,parent,url", 1, true), command())
  fake.succeed(repo("me", "app"))
  assert(command():find("gh issue list -R github.com/me/app --state open", 1, true), command())
  fake.succeed({ issue(2, "Second"), issue(1, "First") })
  eq(fake.sections.github.title, "GitHub")
  eq(shown(), "# me/app\n-\n  Second\n  # #2\n-\n  First\n  # #1")
end)

test("lists the issues of the parent of a fork", function()
  start()
  fake.succeed(repo("me", "app", "upstream"))
  assert(command():find("-R github.com/upstream/app ", 1, true), command())
  fake.succeed({ issue(1, "First") })
  eq(shown(), "# upstream/app\n-\n  First\n  # #1")
end)

test("keeps the host of GitHub Enterprise", function()
  start()
  local data = repo("me", "app")
  data.url = "https://ghe.example.com/me/app"
  fake.succeed(data)
  assert(command():find("-R ghe.example.com/me/app ", 1, true), command())
end)

test("shows pull requests, labels and assignees below the title", function()
  start()
  answer({
    issue(7, "Crash", {
      labels = { { name = "bug" }, { name = "linux" } },
      assignees = { { login = "alice" }, { login = "bob" } },
      closedByPullRequestsReferences = { pull(8, "me", "app"), pull(9, "other", "lib") },
    }),
  })
  eq(
    shown(),
    "# me/app\n-\n  Crash\n  # #7 · PR #8 · PR other/lib#9\n  # bug · linux · @alice · @bob"
  )
end)

test("splits headings that are wider than the sidebar, which does not wrap them", function()
  start()
  local name = ("n"):rep(40)
  fake.succeed(repo("me", name))
  fake.succeed({
    issue(1, "Long", { labels = { { name = ("x"):rep(35) }, { name = "bug" } } }),
    issue(2, "Wide", { labels = { { name = ("あ"):rep(16) } } }),
  })
  eq(
    shown(),
    table.concat({
      "# me/" .. ("n"):rep(30),
      "# " .. ("n"):rep(10),
      "-",
      "  Long",
      "  # #1",
      "  # " .. ("x"):rep(30),
      "  # xxxxx · bug",
      "-",
      "  Wide",
      "  # #2",
      "  # " .. ("あ"):rep(15),
      "  # あ",
    }, "\n")
  )
end)

test("a repository name has more room than the headings in a card", function()
  start()
  fake.succeed(repo("ChomoLungma8848", "github.kugutsu"))
  fake.succeed({})
  eq(shown(), "# ChomoLungma8848/github.kugutsu\nNo open issues")
end)

test("splits headings of wide letters earlier", function()
  start()
  answer({
    issue(1, "Wide", { labels = { { name = ("W"):rep(25) } } }),
    issue(2, "Mixed", { labels = { { name = ("mw@%"):rep(6) } } }),
  })
  eq(
    shown(),
    table.concat({
      "# me/app",
      "-",
      "  Wide",
      "  # #1",
      "  # " .. ("W"):rep(20),
      "  # WWWWW",
      "-",
      "  Mixed",
      "  # #2",
      "  # " .. ("mw@%"):rep(5),
      "  # mw@%",
    }, "\n")
  )
end)

test("says when there are no open issues", function()
  start()
  answer({})
  eq(shown(), "# me/app\nNo open issues")
end)

test("max_issues limits the list and says when there are more", function()
  start({ max_issues = 2 })
  fake.succeed(repo("me", "app"))
  -- one more than shown, to know whether there are more
  assert(command():find("--limit 3 ", 1, true), command())
  fake.succeed({ issue(3, "C"), issue(2, "B"), issue(1, "A") })
  eq(shown(), "# me/app\n-\n  C\n  # #3\n-\n  B\n  # #2\nOnly the newest 2 are shown")

  fake.fire(INTERVAL)
  answer({ issue(2, "B"), issue(1, "A") })
  eq(shown(), "# me/app\n-\n  B\n  # #2\n-\n  A\n  # #1")
end)

-- Failures of gh (messages of gh 2.106.0) ----------------------------------

local NOT_GITHUB = "Not a GitHub repository"
local NOT_LOGGED_IN = "gh is not logged in. Run: gh auth login"
for _, case in ipairs({
  { "gh is missing", 127, "sh: line 1: exec: gh: not found", "gh is not installed" },
  {
    "not logged in",
    4,
    "To get started with GitHub CLI, please run:  gh auth login",
    NOT_LOGGED_IN,
  },
  { "bad token", 1, "HTTP 401: Bad credentials (https://api.github.com/graphql)", NOT_LOGGED_IN },
  {
    "no git repository",
    1,
    "failed to run git: fatal: not a git repository (or any of the parent directories): .git",
    NOT_GITHUB,
  },
  { "no remotes", 1, "no git remotes found", NOT_GITHUB },
  {
    "other host",
    1,
    "none of the git remotes configured for this repository point to a known GitHub host. "
      .. "To tell gh about a new GitHub host, please use `gh auth login`",
    NOT_GITHUB,
  },
}) do
  local name, code, stderr, message = table.unpack(case)
  test("explains the failure: " .. name, function()
    start()
    answer({ issue(1, "First") })
    fake.fire(INTERVAL)
    fake.finish({ code = code, stderr = stderr .. "\n" })
    eq(shown(), message)
  end)
end

-- Refreshing ---------------------------------------------------------------

test("setup shows a placeholder and runs nothing until the options are final", function()
  fake = fake_kugutsu.install()
  package.loaded.github = nil
  require("github").setup()
  eq(shown(), "…")
  eq(#fake.commands, 0)
end)

test("refreshes every interval, 2 minutes by default", function()
  start()
  answer({})
  fake.fire(INTERVAL)
  eq(#fake.commands, 3)

  start({ interval = 5000 })
  answer({})
  fake.fire(5000)
  eq(#fake.commands, 3)
end)

test("refresh() refreshes now, unless a refresh is running", function()
  local github = start()
  github.refresh()
  eq(#fake.commands, 1)
  fake.succeed(repo("me", "app"))
  github.refresh()
  eq(#fake.commands, 2)
  fake.succeed({})
  github.refresh()
  eq(#fake.commands, 3)
end)

test("refreshes soon after the active pane moves to another directory", function()
  start()
  answer({})
  fake.fire(WATCH)
  eq(#fake.commands, 2)
  fake.cwd = "/other"
  fake.fire(WATCH)
  eq(#fake.commands, 3)
  eq(fake.commands[3].cmd[5], "/other")
end)

test("a move during a refresh is picked up after it", function()
  start()
  fake.cwd = "/other"
  fake.fire(WATCH)
  eq(#fake.commands, 1)
  answer({})
  fake.fire(WATCH)
  eq(fake.commands[3].cmd[5], "/other")
end)

test("a pane without a directory keeps the last one", function()
  start()
  answer({})
  fake.cwd = nil
  fake.fire(WATCH)
  eq(#fake.commands, 2)
  fake.fire(INTERVAL)
  eq(fake.commands[3].cmd[5], "/repo")
end)

test("says when no directory is known yet", function()
  fake = fake_kugutsu.install()
  fake.cwd = nil
  package.loaded.github = nil
  require("github").setup()
  fake.fire(1)
  eq(#fake.commands, 0)
  eq(shown(), "The active pane has no directory")
  fake.cwd = "/repo"
  fake.fire(WATCH)
  eq(#fake.commands, 1)
end)

test("other errors are shown above the last list of the same directory", function()
  start()
  answer({ issue(1, "First") })
  for _ = 1, 2 do
    fake.fire(INTERVAL)
    fake.finish({ code = 1, stderr = "\n  error connecting to api.github.com  \nmore\n" })
    eq(shown(), "Error: error connecting to api.github.com\n# me/app\n-\n  First\n  # #1")
  end

  fake.cwd = "/other"
  fake.fire(WATCH)
  fake.finish({ code = 2 })
  eq(shown(), "Error: exit code 2")
end)

test("a failure of the second command is shown and does not block refreshing", function()
  start()
  fake.succeed(repo("me", "app"))
  fake.finish({ code = 1, stderr = "the 'me/app' repository has disabled issues" })
  eq(shown(), "Error: the 'me/app' repository has disabled issues")
  fake.fire(INTERVAL)
  eq(#fake.commands, 3)
end)

test("unexpected output is an error and does not block refreshing", function()
  start()
  fake.finish({ code = 0, stdout = "garbage" })
  eq(shown(), "Error: unexpected output of gh")
  fake.fire(INTERVAL)
  fake.succeed({})
  eq(shown(), "Error: unexpected output of gh")
  fake.fire(INTERVAL)
  fake.succeed(repo("me", "app"))
  fake.succeed({ {} })
  eq(shown(), "Error: unexpected output of gh")
end)

test("a command killed by a signal is an error", function()
  start()
  fake.finish({})
  eq(shown(), "Error: killed by a signal")
end)

test("setup again stops the timers and ignores the running command", function()
  local github = start()
  local old = fake.commands[1]
  local timers = { table.unpack(fake.timers) }
  github.setup({ interval = 1000 })
  for _, timer in ipairs(timers) do
    eq(timer.stopped, true)
  end
  fake.fire(1)
  eq(#fake.commands, 2)
  old.callback({ code = 1, stdout = "", stderr = "old" })
  eq(shown(), "…")
  answer({})
  eq(shown(), "# me/app\nNo open issues")
end)

test("toggle hides and shows the section", function()
  local github = start()
  github.toggle()
  eq(fake.hidden.github, true)
  github.toggle()
  eq(fake.hidden.github, false)
end)

-- Setup errors -------------------------------------------------------------

test("invalid options are errors", function()
  local github = start()
  for _, case in ipairs({
    { "x", "github: opts must be a table" },
    { { keymap = "<prefix>i" }, "github: unknown option 'keymap'" },
    { { interval = 0 }, "github: interval must be an integer between 1 and 2147483647" },
    { { interval = 1.5 }, "github: interval must be an integer" },
    { { interval = 2 ^ 31 | 0 }, "github: interval must be an integer" },
    { { max_issues = "10" }, "github: max_issues must be an integer between 1 and 1000" },
    { { max_issues = 1001 }, "github: max_issues must be an integer" },
  }) do
    raises(function()
      github.setup(case[1])
    end, case[2])
  end
end)

test("an old Kugutsu without the required API is reported", function()
  local github = start()
  kugutsu.pane = nil
  raises(function()
    github.setup()
  end, "github: kugutsu.pane is missing; update Kugutsu")
end)

test("plugin/github.lua starts with the default options", function()
  fake = fake_kugutsu.install()
  package.loaded.github = nil
  dofile("plugin/github.lua")
  eq(shown(), "…")
end)

print(string.format("\n%d tests, %d failures", count, failures))
os.exit(failures == 0 and 0 or 1)
