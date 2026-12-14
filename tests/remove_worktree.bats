#!/usr/bin/env bats

setup() {
  source "${BATS_TEST_DIRNAME}/../bin/wt"

  TEST_TMP_DIR="$(mktemp -d)"
  export WT_BASE_DIR="$TEST_TMP_DIR/worktrees"
  mkdir -p "$WT_BASE_DIR"

  MAIN_REPO="$TEST_TMP_DIR/main_repo"
  mkdir -p "$MAIN_REPO"
  cd "$MAIN_REPO"

  # Configure git for tests to avoid warnings
  git init -q -b main
  git config user.name "Test User"
  git config user.email "test@example.com"
  git commit -q --allow-empty -m "initial"
}

teardown() {
  rm -rf "$TEST_TMP_DIR"
}

@test "remove_worktree dies when no worktree exists for branch" {
  run remove_worktree "no-such-branch"
  [ "$status" -eq 1 ]
  [[ "$output" == *"no worktree found for branch: no-such-branch"* ]]
}

@test "remove_worktree removes the worktree and deletes a merged branch" {
  create_worktree "merged-feature" > /dev/null

  run remove_worktree "merged-feature"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Removed worktree: merged-feature"* ]]
  [[ "$output" == *"Deleted branch: merged-feature"* ]]

  [ ! -d "$WT_BASE_DIR/merged-feature" ]
  ! git show-ref --verify --quiet "refs/heads/merged-feature"
}

@test "remove_worktree removes a worktree whose only untracked files are gitignored" {
  printf '.env\nnode_modules/\n' > .gitignore
  git add .gitignore
  git commit -q -m "ignore artifacts"
  create_worktree "with-artifacts" > /dev/null
  printf 'API_KEY=1\n' > "$WT_BASE_DIR/with-artifacts/.env"
  mkdir -p "$WT_BASE_DIR/with-artifacts/node_modules/pkg"
  touch "$WT_BASE_DIR/with-artifacts/node_modules/pkg/index.js"

  run remove_worktree "with-artifacts"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Removed worktree: with-artifacts"* ]]
  [ ! -d "$WT_BASE_DIR/with-artifacts" ]
}

@test "remove_worktree refuses to delete untracked files without a terminal to ask on" {
  create_worktree "new-work" > /dev/null
  printf 'print("hi")\n' > "$WT_BASE_DIR/new-work/new_source.py"

  run remove_worktree "new-work"
  [ "$status" -eq 1 ]
  [[ "$output" == *"1 untracked file(s)"* ]]
  [[ "$output" == *"new_source.py"* ]]
  [[ "$output" == *"wt -f -d new-work"* ]]
  [ -f "$WT_BASE_DIR/new-work/new_source.py" ]
}

@test "remove_worktree deletes untracked files when forced" {
  create_worktree "new-work" > /dev/null
  touch "$WT_BASE_DIR/new-work/new_source.py"

  run remove_worktree "new-work" all
  [ "$status" -eq 0 ]
  [ ! -d "$WT_BASE_DIR/new-work" ]
}

@test "files made by .wtconfig copy and link hooks don't block removal" {
  printf 'SECRET=1\n' > .env
  mkdir -p node_modules/pkg cfg
  touch node_modules/pkg/index.js cfg/local.yml
  printf 'copy = .env\ncopy = cfg/\nlink = node_modules\n' > .wtconfig
  git add .wtconfig
  git commit -q -m "wtconfig"
  create_worktree "hooked" > /dev/null
  [ -f "$WT_BASE_DIR/hooked/.env" ]
  [ -L "$WT_BASE_DIR/hooked/node_modules" ]

  run remove_worktree "hooked"
  [ "$status" -eq 0 ]
  [ ! -d "$WT_BASE_DIR/hooked" ]
  [ -f node_modules/pkg/index.js ]
}

@test "remove_worktree with force removes a worktree with uncommitted changes" {
  printf 'one\n' > tracked.txt
  git add tracked.txt
  git commit -q -m "tracked"
  create_worktree "dirty-feature" > /dev/null
  printf 'two\n' >> "$WT_BASE_DIR/dirty-feature/tracked.txt"

  run remove_worktree "dirty-feature" all
  [ "$status" -eq 0 ]
  [ ! -d "$WT_BASE_DIR/dirty-feature" ]
}

@test "remove_worktree takes a path, to single out one of several detached worktrees" {
  git worktree add -q --detach "$WT_BASE_DIR/d1"
  git worktree add -q --detach "$WT_BASE_DIR/d2"

  run remove_worktree "(detached)"
  [ "$status" -eq 1 ]
  [[ "$output" == *"several worktrees match"* ]]

  run remove_worktree "$WT_BASE_DIR/d2"
  [ "$status" -eq 0 ]
  [ -d "$WT_BASE_DIR/d1" ]
  [ ! -d "$WT_BASE_DIR/d2" ]
}

@test "remove_worktree refuses a detached HEAD with commits on no branch, unless forced" {
  git worktree add -q --detach "$WT_BASE_DIR/det"
  git -C "$WT_BASE_DIR/det" commit -q --allow-empty -m "only here"

  run remove_worktree "$WT_BASE_DIR/det"
  [ "$status" -eq 1 ]
  [[ "$output" == *"commits on no branch"* ]]
  [ -d "$WT_BASE_DIR/det" ]

  run remove_worktree "$WT_BASE_DIR/det" all
  [ "$status" -eq 0 ]
  [ ! -d "$WT_BASE_DIR/det" ]
}

@test "remove_worktree deletes a squash-merged branch" {
  create_worktree "squashed" > /dev/null
  printf 'a\n' > "$WT_BASE_DIR/squashed/a.txt"
  git -C "$WT_BASE_DIR/squashed" add a.txt
  git -C "$WT_BASE_DIR/squashed" commit -q -m "add a"
  printf 'b\n' > "$WT_BASE_DIR/squashed/b.txt"
  git -C "$WT_BASE_DIR/squashed" add b.txt
  git -C "$WT_BASE_DIR/squashed" commit -q -m "add b"
  git merge -q --squash squashed
  git commit -q -m "squash: add a and b"

  run remove_worktree "squashed"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Deleted branch: squashed (squash-merged into main"* ]]
  [[ "$output" == *"undo with: git branch squashed "* ]]
  ! git show-ref --verify --quiet "refs/heads/squashed"
}

@test "removing the worktree you are in moves you to the primary one" {
  create_worktree "here" > /dev/null
  cd "$WT_BASE_DIR/here"

  run remove_worktree "here"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Deleted branch: here"* ]]
  [[ "${lines[${#lines[@]}-1]}" == *"/main_repo" ]]
  [ ! -d "$WT_BASE_DIR/here" ]
}

@test "preRemove hooks run in the worktree before it is removed" {
  printf 'preRemove = echo "$WT_BRANCH" > "$WT_SOURCE/removed.log"\n' > .wtconfig
  create_worktree "hooked" > /dev/null

  run remove_worktree "hooked"
  [ "$status" -eq 0 ]
  [ "$(cat removed.log)" = "hooked" ]
}

@test "a failing preRemove hook keeps the worktree, unless forced" {
  printf 'preRemove = false\n' > .wtconfig
  create_worktree "hooked" > /dev/null

  run remove_worktree "hooked"
  [ "$status" -eq 1 ]
  [[ "$output" == *"preRemove hook failed"* ]]
  [ -d "$WT_BASE_DIR/hooked" ]

  run remove_worktree "hooked" all
  [ "$status" -eq 0 ]
  [ ! -d "$WT_BASE_DIR/hooked" ]
}

@test "remove_worktree refuses when tracked files have uncommitted changes" {
  create_worktree "dirty-feature" > /dev/null
  # Modify a tracked file without committing
  git -C "$WT_BASE_DIR/dirty-feature" commit -q --allow-empty -m "base"
  printf 'changed\n' >> "$WT_BASE_DIR/dirty-feature/tracked.txt"
  git -C "$WT_BASE_DIR/dirty-feature" add tracked.txt

  run remove_worktree "dirty-feature"
  [ "$status" -eq 1 ]
  [[ "$output" == *"uncommitted changes"* ]]
  [ -d "$WT_BASE_DIR/dirty-feature" ]
}

@test "remove_worktree keeps an unmerged branch and says how to force-delete" {
  create_worktree "unmerged-feature" > /dev/null
  git -C "$WT_BASE_DIR/unmerged-feature" commit -q --allow-empty -m "unmerged work"

  run remove_worktree "unmerged-feature"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Removed worktree: unmerged-feature"* ]]
  [[ "$output" == *"Kept branch unmerged-feature"* ]]

  [ ! -d "$WT_BASE_DIR/unmerged-feature" ]
  git show-ref --verify --quiet "refs/heads/unmerged-feature"
}
