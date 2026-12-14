# wt

[![CI](https://github.com/RodrigoEspinosa/wt/actions/workflows/ci.yml/badge.svg)](https://github.com/RodrigoEspinosa/wt/actions/workflows/ci.yml)
[![Lint](https://github.com/RodrigoEspinosa/wt/actions/workflows/lint.yml/badge.svg)](https://github.com/RodrigoEspinosa/wt/actions/workflows/lint.yml)
[![Release](https://img.shields.io/github/v/release/RodrigoEspinosa/wt)](https://github.com/RodrigoEspinosa/wt/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Git worktree manager powered by [fzf](https://github.com/junegunn/fzf).

Quickly list, switch to, create, or remove git worktrees with fuzzy search.

![wt demo](docs/demo.gif)

## Install

### Homebrew

```sh
brew install RodrigoEspinosa/tap/wt
```

### From source

```sh
git clone https://github.com/RodrigoEspinosa/wt.git
cd wt
make install
```

This installs `wt` to `/usr/local/bin` by default. Override with `PREFIX`:

```sh
make install PREFIX=$HOME/.local
```

### Uninstall

```sh
brew uninstall wt            # Homebrew
make uninstall               # from source
```

## Requirements

- `git` 2.5 or newer (for worktree support)
- [fzf](https://github.com/junegunn/fzf)
- [jq](https://jqlang.org) (only for the [herdr](#herdr) integration)

## Quick start

1. Install `wt` (see above).
2. Add shell integration to your rc file:

```sh
# zsh
eval "$(wt init zsh)"

# bash
eval "$(wt init bash)"

# fish
wt init fish | source
```

3. Run `wt` inside any git repository.

## Usage

```sh
wt                    # Interactive fuzzy picker
wt my-feature         # Switch to branch worktree (creates if needed)
wt my-feature main    # Create the branch from main if it doesn't exist
wt -                  # Jump back to the worktree you were in before
wt pr 123             # Check out GitHub PR #123 in a worktree
wt clean              # Review worktrees (size, age, safety) and pick ones to remove
wt clean --list       # Just print that report
wt clean --prune --yes # Prune remotes, then remove every safe worktree non-interactively
wt clean --older-than 14d # Only worktrees untouched for two weeks
wt -d my-feature      # Remove a worktree (asks before deleting untracked files)
wt -f -d my-feature   # Remove it no matter what is in it
wt -l                 # List worktrees (marks current `*`, dirty `!`, ahead/behind)
```

Inside the interactive picker: <kbd>enter</kbd> switches to the highlighted
worktree, <kbd>ctrl-n</kbd> creates a worktree from whatever you've typed, and
<kbd>ctrl-d</kbd> / <kbd>del</kbd> removes the highlighted one.

### Commands

| Command           | Description                                        |
| ----------------- | -------------------------------------------------- |
| `wt`              | Launch fzf to fuzzy-pick a worktree                |
| `wt <branch> [<start-point>]` | Switch to the worktree for `<branch>`, creating it if it doesn't exist. A new branch starts at `<start-point>` (commit, branch, or tag) if given; a branch that only exists on a remote is checked out tracking it |
| `wt -`            | Switch back to the worktree you were in before the last switch |
| `wt pr <number>`  | Fetch a GitHub pull request and check it out in a worktree |
| `wt clean [--list] [--prune] [--older-than <age>] [--yes [--idle]]` | Review every worktree's disk usage, last activity, and removal safety, and multi-select which to remove. `--list` prints the report only; `--prune` fetches/prunes remotes first; `--older-than` keeps only worktrees untouched that long; `--yes` removes every safe worktree without prompting (and idle ones with `--idle`) |
| `wt [-f] -d <branch\|path>` | Remove the worktree for `<branch>` (or at `<path>`), deleting the local branch too if it is merged or squash-merged. See [Removing worktrees](#removing-worktrees) |
| `wt -l`           | List all worktrees, marking the current one (`*`), uncommitted changes (`!`), and ahead/behind upstream |
| `wt init <shell>` | Print shell integration for bash, zsh, or fish     |
| `wt -h`           | Show help                                          |
| `wt -v`           | Show version                                       |

### Worktree hooks (`.wtconfig`)

A fresh worktree is a clean checkout — it's missing the untracked files that make a repo usable (`.env`, `node_modules`, build caches). Drop a `.wtconfig` at the repo root and `wt` will prepare each **newly created** worktree for you:

```ini
# .wtconfig
copy = .env                # copy a file/dir from the primary worktree
copy = .env.local
link = node_modules        # symlink instead of copy (good for big dirs)
postCreate = pnpm install  # shell command run inside the new worktree
preRemove = docker compose down  # shell command run inside a worktree before it is removed
```

- `copy` / `link` / `postCreate` may each appear multiple times; they run in that order.
- `preRemove` runs before `wt -d` or `wt clean` removes a worktree, with the same variables as `postCreate`. If it fails, the worktree is kept.
- `baseDir = <path>` sets where this repo's worktrees live (relative paths resolve against the repo root, `~` expands to your home). `WT_BASE_DIR` overrides it.
- `copy` and `link` sources are resolved against the **primary** worktree; missing sources are skipped with a notice.
- `postCreate` runs with the new worktree as the working directory and can read `$WT_BRANCH`, `$WT_PATH`, and `$WT_SOURCE`.
- All hook output goes to stderr, so the shell wrapper still `cd`s you in cleanly. Set `WT_NO_HOOKS=1` to skip hooks for one run.

### Removing worktrees

`wt -d <branch>` (and <kbd>ctrl-d</kbd> in the picker) only deletes what can be recreated or recovered:

- **Gitignored files** (`node_modules`, build output) and files made by `copy` / `link` hooks never block removal.
- **Other untracked files** may be new work that was never staged. `wt` lists them and asks before deleting; without a terminal to ask on, it refuses.
- **Uncommitted changes to tracked files** and **detached HEADs with commits on no branch** are refused.
- `wt -f -d <branch>` removes the worktree regardless.

The branch is deleted too when it is merged into the default branch. Squash and rebase merges count: `wt` checks whether the branch's combined change already exists on the default branch (locally or on `origin`). Every removal prints the commit it was at and the command to restore a deleted branch:

```
Removed worktree: fix-login (/repo/_worktrees/fix-login), HEAD was a0ff939
Deleted branch: fix-login (squash-merged into origin/main; was a0ff939; undo with: git branch fix-login a0ff939)
```

Detached worktrees all show as `(detached)`, so remove one by path: `wt -d _worktrees/spike`. If you remove the worktree you are standing in, the shell wrapper moves you to the primary worktree.

### `wt pr`

`wt pr <number>` fetches `refs/pull/<number>/head` from `origin` (or your first remote) into a local branch and checks it out in a worktree — perfect for reviewing a PR without disturbing your current work. If [`gh`](https://cli.github.com) is installed, the worktree is named after the PR's head branch; otherwise it falls back to `pr-<number>`.

### `wt clean`

Agents can leave a lot of worktrees behind. `wt clean` lists every worktree except the primary checkout, with its disk usage, time since the last git activity in it, and a verdict on whether it can be removed. Safe ones come first, largest first:

```
4 worktree(s) · 1.3G on disk · 2 safe to remove (1.2G)
safe        1.2G   3d  agent/fix-login               merged into main
safe           -    -  agent/old-spike               directory already deleted
idle         48M   5h  agent/refactor-api            not merged (branch kept)
dirty        52M  12m  agent/new-parser              3 uncommitted change(s)
```

| Verdict     | Meaning | Removable |
| ----------- | ------- | --------- |
| `safe`      | Merged into the default branch (squash and rebase merges included) or upstream gone, with nothing uncommitted; or the directory is already deleted | yes |
| `idle`      | Not merged, nothing uncommitted. The worktree goes; the branch and its commits stay | yes |
| `untracked` | Has untracked (not gitignored) files that removal would delete | yes, when you pick it |
| `dirty`     | Uncommitted changes to tracked files | no |
| `orphan`    | Detached HEAD with commits no branch or tag holds | no |
| `locked`    | Locked with `git worktree lock` | no |
| `busy`      | A [herdr](#herdr) agent is working or waiting on input in it | no |
| `current`   | The worktree you're running `wt` from | no |

In the picker, `Tab` marks a worktree and `Ctrl-A` marks everything shown, so type `safe` then `Ctrl-A` to select every safe one. `Ctrl-/` switches the preview between the overview and diff views. `Enter` removes the marked worktrees and skips any that can't be removed. Gitignored files (`node_modules`, build output) never block removal, and a branch is deleted only when it's fully merged.

- `--list` prints the report without the picker (this is also what you get without fzf).
- `--prune` runs `git fetch --all --prune` first, so branches whose upstream was deleted on the remote are detected as gone.
- `--yes` (alias `--all`) skips the picker and removes every `safe` worktree. Handy for scripts and CI. Add `--idle` to remove `idle` worktrees too; their unmerged branches are kept.
- `--older-than <age>` limits the report, the picker, and `--yes` to worktrees with no git activity for that long: `30m`, `12h`, `14d`, `2w`. For example, `wt clean --yes --idle --older-than 30d` sweeps up abandoned agent worktrees without touching recent ones.

### Shell integration

`wt` prints the selected worktree path to stdout. A subprocess can't change the parent shell's working directory, so `wt init <shell>` outputs a thin wrapper function that captures the path and `cd`s into it. It also provides tab completions for branches, worktrees, and options.

### herdr

Inside a [herdr](https://herdr.dev) pane, set `WT_HERDR=workspace` to have `wt` open each worktree as its own herdr workspace instead of `cd`-ing the current shell:

```sh
export WT_HERDR=workspace
```

- `wt <branch>`, `wt pr <n>`, and the picker open (or focus, if already open) a workspace for the worktree, grouped under the repo in herdr's sidebar.
- `wt -d` and `wt clean` close that worktree's workspace after removing it. They leave the workspace you're running `wt` from open, and refuse to remove a worktree while an agent in its workspace is still working or waiting on input.
- The picker and `wt -l` show the state of each worktree's agent (`● working`, `◆ blocked`, `✓ done`); idle agents are left unmarked.
- Requires [jq](https://jqlang.org) to look up workspaces.
- If herdr can't open the workspace, `wt` falls back to `cd`. Outside herdr (`HERDR_ENV` unset), the setting has no effect.

### Keyboard shortcuts (fzf picker)

| Key             | Action                                            |
| --------------- | ------------------------------------------------- |
| `Enter`         | Select worktree (prints path)                     |
| `Ctrl-N`        | Create a worktree from the typed query            |
| `Ctrl-D` / `Del`| Delete the highlighted worktree                   |
| `Tab`           | Cycle the preview pane's view                     |

The preview pane on the right has two views, switched with `Tab`:

- **overview**: the working-tree status and the last 10 commits, plus the herdr agent's state when the [herdr integration](#herdr) is on.
- **diff**: the commits on this branch that aren't on the default branch (`origin/<default>` when it exists), their combined diffstat, and any uncommitted changes.

## Environment variables

| Variable      | Description                        | Default                  |
| ------------- | ---------------------------------- | ------------------------ |
| `WT_BASE_DIR` | Parent directory for new worktrees | `<repo>/_worktrees` |
| `WT_NO_HOOKS` | When set, skip `.wtconfig` copy/link/postCreate/preRemove hooks | _(unset)_ |
| `WT_HERDR`    | Set to `workspace` to open worktrees as [herdr](#herdr) workspaces | _(unset)_ |

When `WT_BASE_DIR` is not set, `wt` uses the `baseDir` key from `.wtconfig` if present, otherwise a `_worktrees/` directory at the root of the repository. Branch names with slashes (e.g. `rec/my-branch`) are flattened to a single directory (`_worktrees/rec-my-branch`); the branch itself keeps its original name. If two branches would flatten to the same directory (e.g. `rec/foo` and `rec-foo`), `wt` refuses to create the second rather than dropping you in the wrong worktree.

## Man page

A man page is included at `doc/wt.1`. `make install` installs it alongside the
binary. To install just the man page:

```sh
# With make
make install-man

# Or manually
cp doc/wt.1 /usr/local/share/man/man1/
```

After installing, view it with `man wt`.

## License

[MIT](LICENSE)
