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

@test "create_worktree simply echoes the path if directory already exists" {
  mkdir -p "$WT_BASE_DIR/existing-dir"

  run create_worktree "existing-dir"
  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = "$WT_BASE_DIR/existing-dir" ]
}

@test "create_worktree creates a new branch and worktree if branch does not exist" {
  run create_worktree "new-feature"
  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = "$WT_BASE_DIR/new-feature" ]

  # Verify side effects
  [ -d "$WT_BASE_DIR/new-feature" ]

  # Verify the new branch exists in the main repo
  git show-ref --verify --quiet "refs/heads/new-feature"

  # Verify it's a git repository (worktree)
  cd "$WT_BASE_DIR/new-feature"
  [ "$(git rev-parse --is-inside-work-tree)" = "true" ]
}

@test "create_worktree checks out an existing branch if it already exists" {
  # Create a branch first
  git branch "existing-branch"

  run create_worktree "existing-branch"
  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = "$WT_BASE_DIR/existing-branch" ]

  # Verify side effects
  [ -d "$WT_BASE_DIR/existing-branch" ]

  cd "$WT_BASE_DIR/existing-branch"
  [ "$(git branch --show-current)" = "existing-branch" ]
}

@test "create_worktree flattens slashes in branch name to a single directory" {
  run create_worktree "rec/my-branch"
  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = "$WT_BASE_DIR/rec-my-branch" ]

  [ -d "$WT_BASE_DIR/rec-my-branch" ]
  [ ! -d "$WT_BASE_DIR/rec/my-branch" ]

  # The branch itself keeps the slash
  git show-ref --verify --quiet "refs/heads/rec/my-branch"

  cd "$WT_BASE_DIR/rec-my-branch"
  [ "$(git branch --show-current)" = "rec/my-branch" ]
}

@test "create_worktree creates a new branch from a start_point if provided" {
  # Create a commit to start from
  git checkout -q -b base-branch
  git commit -q --allow-empty -m "base commit"
  local start_commit="$(git rev-parse HEAD)"

  # Go back to main
  git checkout -q main

  run create_worktree "feature-from-base" "base-branch"
  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = "$WT_BASE_DIR/feature-from-base" ]

  # Verify side effects
  [ -d "$WT_BASE_DIR/feature-from-base" ]

  cd "$WT_BASE_DIR/feature-from-base"
  [ "$(git branch --show-current)" = "feature-from-base" ]
  [ "$(git rev-parse HEAD)" = "$start_commit" ]
}

@test "create_worktree refuses a dir already used by another branch (safe_dirname collision)" {
  # "rec-foo" and "rec/foo" both flatten to the directory "rec-foo".
  create_worktree "rec-foo" > /dev/null

  run create_worktree "rec/foo"
  [ "$status" -eq 1 ]
  [[ "$output" == *"already used by branch 'rec-foo'"* ]]

  # The colliding branch must not have been created.
  ! git show-ref --verify --quiet "refs/heads/rec/foo"
}

@test "goto_worktree passes the start_point through to create_worktree" {
  git checkout -q -b base-branch
  git commit -q --allow-empty -m "base commit"
  local start_commit="$(git rev-parse HEAD)"
  git checkout -q main

  run goto_worktree "feature-via-goto" "base-branch"
  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = "$WT_BASE_DIR/feature-via-goto" ]

  cd "$WT_BASE_DIR/feature-via-goto"
  [ "$(git rev-parse HEAD)" = "$start_commit" ]
}

@test "create_worktree tracks a branch that only exists on the remote" {
  git init -q --bare "$TEST_TMP_DIR/origin.git"
  git remote add origin "$TEST_TMP_DIR/origin.git"
  git checkout -q -b teammate
  git commit -q --allow-empty -m "teammate work"
  git push -q origin teammate
  git checkout -q -
  git branch -q -D teammate

  run create_worktree "teammate"
  [ "$status" -eq 0 ]
  [ "$(git -C "$WT_BASE_DIR/teammate" log -1 --format=%s)" = "teammate work" ]
  [ "$(git -C "$WT_BASE_DIR/teammate" rev-parse --abbrev-ref '@{upstream}')" = "origin/teammate" ]
}
