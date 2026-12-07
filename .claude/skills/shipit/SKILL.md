---
name: shipit
description: Merge a Flyby: Roman Telescope PR Bryon has OK'd. It squash-merges (or sets it to merge once CI passes), removes the worktree and branch, updates main, and says what's ready next. With nothing named, it ships the one open PR from this conversation without asking. Use for "/shipit", "/shipit #N", "ship it", "merge it", "land it".
---

# /shipit [#N]

Typing `/shipit` (or "ship it", "merge it") is Bryon's OK to merge. A comment on GitHub isn't.

## 1. Which PR

In this order:
1. **Named**: a PR number, or an issue number (its PR: `gh pr list --state open --search "<N>"`).
2. **This conversation's PR**: the open PRs this conversation opened or worked on (check each is still open: `gh pr view <PR> --json state`). If there's **exactly one, ship it without asking**. If there are several, ask which, listing them.
3. **This worktree's branch**: `gh pr view --json number,state` from the worktree you're in. Ship it if it's open.
4. **Otherwise**: sweep up (below), then list the open PRs with their checks and ask which to ship.

Never merge more than that one PR, or the ones Bryon named.

## 2. Check it

`gh pr view <PR> --json state,mergeable,mergeStateStatus,statusCheckRollup,title,headRefName`
- **Conflicts**: in its worktree, `git fetch origin main && git merge origin/main`, fix, rerun the checks, push, then go on.
- **Failing checks**: say which, and fix them on the branch first. Never merge red.
- **Title**: the squash commit takes the PR's title, so make sure it's good Conventional Commits first (`gh pr edit <PR> --title …`).

## 3. Merge

`gh pr merge <PR> --squash --delete-branch` if the checks have passed. Add `--auto` while they're still running, so GitHub merges it once they pass. A PR body with `Closes #N` closes its issue.

## 4. Clean up, once it's merged

- stop any dev server or Terminal tab serving that worktree
- `git worktree remove .claude/worktrees/<branch>` (it refuses if anything is uncommitted: report that rather than forcing it)
- `git branch -D <branch>`
- in the main checkout, `git pull --ff-only` if it's on `main` and clean

With `--auto` still waiting on CI, say so and do the cleanup once it merges (or on the next `/shipit`).

## 5. Report

The merge commit and what's ready next: open `task` or `bug` issues with no open questions or blockers, small and old first.

## Sweeping up

Find worktrees and local branches whose PRs have merged or closed (`git worktree list`, then `gh pr list --state all --head <branch>` for each), and clean them up as in step 4. Never touch a worktree with uncommitted work, or one whose PR is still open.
