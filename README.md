# github.kugutsu

Show the open issues of the GitHub repository you are working in, in the right sidebar of [Kugutsu](https://github.com/myuron/kugutsu).

```
GitHub
myuron/kugutsu
╭──────────────────────────────╮
│ Fix italic CJK text drawn as │
│ tofu on Linux                │
│ #143 · PR #145 · bug         │
│ @ChomoLungma8848             │
╰──────────────────────────────╯
╭──────────────────────────────╮
│ Hide the tab bar when the    │
│ active workspace has only    │
│ one tab                      │
│ #124 · feature               │
╰──────────────────────────────╯
```

- The repository is the one of the directory of the active pane. The list follows within a few seconds when you move to another pane or directory. A pane without a directory, such as a chat view, keeps the last list.
- In a fork, the issues of the repository it was forked from are shown.
- Issues are listed newest first, with their number, linked pull requests, labels and assignees.

## Requirements

- Kugutsu with `kugutsu.sidebar` items, `kugutsu.timer`, `kugutsu.system`, `kugutsu.json` and `kugutsu.pane`
- [GitHub CLI](https://cli.github.com/) (`gh`, tested with 2.106.0) on `PATH`, logged in with `gh auth login`

## Installation

Add the plugin to `~/.config/kugutsu/init.lua`:

```lua
kugutsu.plugins.setup({ "ChomoLungma8848/github.kugutsu" })
```

Then resolve and clone it:

```sh
kugutsu lock
kugutsu install
```

Reload the configuration with `Ctrl-b` `r` (or restart Kugutsu).

## Options

```lua
kugutsu.plugins.setup({
  { "ChomoLungma8848/github.kugutsu", opts = { interval = 5 * 60 * 1000, max_issues = 10 } },
})
```

| Option | Default | Description |
| --- | --- | --- |
| `interval` | `120000` | Refresh interval in milliseconds. A refresh is skipped while the previous one is still in progress |
| `max_issues` | `20` | Number of issues shown, up to 1000. A note below the list tells when there are more |

Unknown options and invalid values are errors.

## Key mappings

The plugin does not map any key. Map the functions yourself:

```lua
kugutsu.keymap.set("<prefix>i", function()
  require("github").toggle()
end, { desc = "Toggle GitHub issues" })

kugutsu.keymap.set("<prefix>shift-i", function()
  require("github").refresh()
end, { desc = "Refresh GitHub issues" })
```

A hidden section keeps being refreshed.

## Messages

| Message | Meaning |
| --- | --- |
| `gh is not installed` | `gh` is not on the `PATH` of Kugutsu |
| `gh is not logged in. Run: gh auth login` | `gh` has no valid login |
| `Not a GitHub repository` | The directory is not in a Git repository, or no remote is on GitHub |
| `No open issues` | The repository has no open issues |
| `The active pane has no directory` | No directory has been found since Kugutsu started |
| `Error: ...` | Any other failure, e.g. no network. The last list stays below it, and the next refresh tries again |

## Development

```sh
nix develop          # or direnv allow
lua tests/run.lua    # tests with a fake kugutsu API
nix flake check      # tests and formatting
nix fmt
```

Inside the devShell, `KUGUTSU_CONFIG` points to `./init.lua` (ignored by Git). Load this checkout there with `{ dir = "." }`.

`lua/github/issues.lua` holds everything specific to issues. `section.lua` (refreshing and errors), `options.lua`, `command.lua`, `headings.lua` and `tests/fake_kugutsu.lua` do not depend on GitHub.

## License

[MIT](LICENSE)
