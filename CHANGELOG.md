# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.8.0] - 2026-12-15

### Added

- `wt -` switches back to the worktree you were in before the last switch.
- `wt clean --older-than <age>` (`30m`, `12h`, `14d`, `2w`) limits the report,
  the picker, and `--yes` to worktrees with no git activity for that long.
- `wt clean --yes --idle` also removes idle worktrees, keeping their unmerged
  branches.
- `preRemove` hooks in `.wtconfig` run inside a worktree before it is removed;
  a failing hook keeps the worktree.
- `wt -f -d` removes a worktree regardless of uncommitted changes, untracked
  files, or commits on no branch.
- `wt -d` accepts a worktree path as well as a branch, to single out one of
  several detached worktrees.
- Removal prints the commit the worktree was at and the command to restore a
  deleted branch.
- Completions offer remote branches and the new options.

### Changed

- `wt -d` and the picker's delete no longer silently delete untracked files
  that aren't gitignored: they are listed and you are asked first, and without
  a terminal the removal is refused. Gitignored files and files made by
  `copy`/`link` hooks still never block removal.
- Squash- and rebase-merged branches now count as merged, checked against the
  local default branch and its `origin` copy: `wt clean` reports them as
  `safe`, and removal deletes the branch.
- `wt <branch>` checks out a branch that only exists on a remote, tracking it,
  instead of creating a new branch of that name from HEAD.

### Fixed

- Deleting a detached worktree from the picker could remove a different
  detached worktree than the highlighted one, and skipped the check for
  commits on no branch.
- `wt -d` on the worktree you are in left the shell in a deleted directory and
  failed to delete the merged branch; it now moves you to the primary worktree.
- A failed `git worktree remove` during `wt clean` was reported as removed.

### Security

- Bash completion no longer shell-expands branch names, so a branch named
  like `$(cmd)` is not executed when completing.

## [0.7.0] - 2026-10-19

### Added

- herdr integration: with `WT_HERDR=workspace` inside a herdr pane, switching to
  a worktree (`wt <branch>`, `wt pr`, the picker) opens or focuses it as a herdr
  workspace instead of `cd`-ing the current shell. `wt -d` and `wt clean` close
  the removed worktree's workspace, and refuse to remove a worktree while an
  agent in its workspace is still working or waiting on input.
- Picker preview views: press `tab` to cycle the preview pane between an
  overview (status and recent commits) and a diff view showing the branch's own
  commits, diffstat, and uncommitted changes against the default branch.
- With the herdr integration on, the picker and `wt -l` show each worktree's
  agent state (working, blocked, done), and the overview preview names it.

- `wt clean` now reviews every worktree, not just merged ones: each row shows
  its disk usage, time since the last git activity, and a verdict (`safe`,
  `idle`, `untracked`, or a refused `dirty`, `orphan`, `locked`, `busy`,
  `current`), sorted safest and largest first, with a summary of how much the
  safe ones would free. `ctrl-a` marks every row shown, and the preview gains
  the overview/diff views (`ctrl-/`). `wt clean --list` prints the report
  without the picker. Worktrees whose directory was deleted by hand are pruned.

### Changed

- `wt clean --yes` removes only `safe` worktrees, so it no longer deletes a
  merged worktree's untracked files.
- `wt -d` and `wt clean` never delete the default branch, even when it is
  merged into the current HEAD.
- The picker's status checks use `git --no-optional-locks`, so they don't
  refresh the index and collide with agents running git in those worktrees.
- The herdr integration now parses herdr's JSON with `jq`, which it requires.
  Worktree paths containing characters that JSON escapes (quotes, backslashes)
  no longer slip past the check that refuses to remove a worktree an agent is
  still busy in.

## [0.6.1] - 2026-06-29

### Changed

- The picker and `wt -l` now compute each worktree's status (`!`, `↑N`/`↓N`) in
  parallel instead of one at a time, and stream rows into fzf as they finish, so
  the picker appears instantly on repos with many worktrees instead of blocking
  on a serial run of `git status` per worktree.

### Fixed

- Slow git operations now show a spinner instead of appearing frozen: deleting a
  worktree (`git worktree remove`, e.g. on a large `node_modules`), creating one
  (`git worktree add`), and `wt pr` (the network fetch and checkout). Falls back
  to a plain run with a one-line breadcrumb when output isn't a terminal.

## [0.6.0] - 2026-06-28

### Added

- The interactive picker can now **create** a worktree: type a name and press
  `ctrl-n` to create (or switch to) it, instead of dropping back to the command
  line.
- `wt -l` and the picker now show worktree state: `*` marks the worktree you're
  in, `!` flags uncommitted changes, and `↑N`/`↓N` show how far each branch sits
  ahead/behind its upstream. The picker preview also shows working-tree status.
- `wt clean` accepts `--prune` (run `git fetch --all --prune` first so deleted
  upstreams are detected) and `--yes`/`--all` (remove every candidate without
  the fzf prompt, for scripts and CI).
- `.wtconfig` gains a `baseDir` key to set the worktree parent directory per
  repo. Relative paths resolve against the repo root and a leading `~` expands;
  `WT_BASE_DIR` still overrides it.

### Fixed

- Creating a worktree whose flattened directory name collides with an existing
  worktree for a different branch (e.g. `rec/foo` vs `rec-foo`) now fails with a
  clear error instead of silently switching to the wrong worktree.

### Changed

- `make install` now installs the man page as well as the binary.

## [0.5.1] - 2026-06-26

### Fixed

- The worktree picker now also deletes on the `del` (forward-delete) key, not
  just `ctrl-d`. The key was never registered with fzf's `--expect`, so pressing
  it did nothing.

## [0.5.0] - 2026-06-24

### Added

- Worktree hooks via a `.wtconfig` file at the repo root. New worktrees can
  automatically `copy` files (e.g. `.env`), `link` directories (e.g.
  `node_modules`), and run a `postCreate` shell command (e.g. `pnpm install`).
  Hooks run on creation only; set `WT_NO_HOOKS=1` to skip them. The hook command
  receives `WT_BRANCH`, `WT_PATH`, and `WT_SOURCE` in its environment.
- `wt pr <number>` fetches a GitHub pull request (`refs/pull/<n>/head`) into a
  local branch and checks it out in a worktree. Uses `gh` for a friendly branch
  name when available, otherwise `pr-<number>`.
- `wt clean` finds worktrees whose branch is merged into the default branch or
  whose upstream is gone, and removes the ones you select via an fzf
  multi-select list (falls back to a printed list without fzf).

### Changed

- Removing a worktree now forces past untracked files (build artifacts left by
  `postCreate` hooks) but still refuses to delete a worktree with uncommitted
  changes to tracked files.
- Informational messages from worktree removal now go to stderr, keeping stdout
  reserved for the path the shell wrapper `cd`s into.

## [0.4.2] - 2026-06-25

### Fixed

- `ctrl-d` delete in the worktree picker now works. The binding used fzf's
  `execute()`, whose output goes to the terminal rather than the selection, and
  `+abort` exited non-zero — so the delete signal never reached
  `remove_worktree`. The picker now uses `--expect=ctrl-d` to report the pressed
  key and route to deletion correctly.

## [0.4.1] - 2026-06-14

### Changed

- Re-recorded the demo gif for the compact picker UI.

## [0.4.0] - 2026-06-12

### Added

- Compact, adaptive-height fzf layout for the worktree picker.

## [0.3.0] - 2026-06-11

### Added

- Accept a start-point when creating a worktree.
- `remove_worktree` deletes the local branch when it is fully merged.

### Fixed

- `pick_worktree` now requires fzf and handles paths with spaces.

### Changed

- Refreshed the man page header and added `test`/`lint` Make targets.

## [0.2.0] - 2026-04-29

### Added

- Tab completions for bash, zsh, and fish (#19).
- Man page and improved README (#20).

### Changed

- CI: bats test workflow for macOS and Linux (#16), shellcheck lint workflow
  (#17), and release automation (#18).

## [0.1.2] - 2026-04-11

### Fixed

- `list_worktrees`: detect detached state via the `detached` marker, not the
  HEAD line (#13).
- fish: quote `$result` in the shell wrapper (#7).

### Tests

- Added bats tests for `create_worktree` (#14), `repo_root` (#11), and
  `pick_worktree` (#10); covered empty and spaced `WT_BASE_DIR` (#8).

## [0.1.1] - 2026-04-11

### Security

- Fixed improper string trimming via xargs (#4).

### Changed

- Optimized worktree lookup by combining awk processes (#2).
- Extracted a common worktree path lookup function (#1).
- Expanded the README with a demo gif, uninstall, and requirements.

[Unreleased]: https://github.com/RodrigoEspinosa/wt/compare/v0.8.0...HEAD
[0.8.0]: https://github.com/RodrigoEspinosa/wt/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/RodrigoEspinosa/wt/compare/v0.6.1...v0.7.0
[0.6.1]: https://github.com/RodrigoEspinosa/wt/compare/v0.6.0...v0.6.1
[0.6.0]: https://github.com/RodrigoEspinosa/wt/compare/v0.5.1...v0.6.0
[0.5.1]: https://github.com/RodrigoEspinosa/wt/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/RodrigoEspinosa/wt/compare/v0.4.2...v0.5.0
[0.4.2]: https://github.com/RodrigoEspinosa/wt/compare/v0.4.1...v0.4.2
[0.4.1]: https://github.com/RodrigoEspinosa/wt/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/RodrigoEspinosa/wt/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/RodrigoEspinosa/wt/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/RodrigoEspinosa/wt/compare/v0.1.2...v0.2.0
[0.1.2]: https://github.com/RodrigoEspinosa/wt/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/RodrigoEspinosa/wt/compare/v0.1.0...v0.1.1
