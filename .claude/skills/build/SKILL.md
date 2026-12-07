---
name: build
description: Build one Flyby: Roman Telescope task end to end. It checks open PRs for overlap, branches from a fresh main in a worktree, builds, checks, and opens a PR that closes the issue. Use when Bryon types /build #N, /build <description>, or /build with nothing to pick from what's ready. Add "ship" to have the PR merge itself once CI passes.
---

# /build [#N | description] [ship]

One task, one branch, one PR. With **ship** (`/build 12 ship`), the PR merges itself once CI passes: for small changes Bryon trusts without trying first.

## 1. Pick the task

- **A number**: `gh issue view N --comments`. **A description**: find the matching open task and confirm it in one line. **Nothing**: list the ready ones (open `task`/`bug` issues with no unticked open questions and no open blockers), small and old first, and ask which.
- **A note** (labeled `note`, or not yet a task): it needs writing up first. Offer `/refine`, or `/task` to write this one up now.
- **A feature**: don't build it whole. If it's `draft`, offer to refine its plan; if `agreed`, build its next task.
- **Open questions** (unticked boxes): ask them, fold the answers into the issue, then go on.
- **In flight**: a pushed `<N>-…` branch or an open PR for it means another session has it. Say which, and ask before going on.
- A task that's a sub-issue of a feature: read the feature first, and treat its Design as settled.

## 2. Check open PRs for overlap

```sh
gh pr list --state open --json number,title,headRefName,files --jq '.[] | {number, title, headRefName, files: [.files[].path]}'
```

The same files, or the same system reworked twice, counts as overlap; two unrelated edits to a big shared file don't. If there is overlap, say so in a line or two and ask: merge that one first, go ahead anyway, or pick something else?

## 3. Branch from a fresh main, in a worktree

```sh
git fetch origin main
git worktree add .claude/worktrees/<N>-<slug> -b <N>-<slug> origin/main
```

`<slug>` is a few words of the title, kebab-case. Never build in the main checkout: it stays on `main` for running the app. If this session already runs in a worktree the app made, branch there instead (`git switch -c <N>-<slug> origin/main`).
- **Claim it**: `git push -u origin <N>-<slug>`, and comment "Building on `<N>-<slug>`" on the issue.
- **Packages**: SwiftPM fetches them on the first `swift build` in the worktree.

## 4. Build it

Keep to the issue. Anything else you notice becomes a new issue (`/note` or `/task`), not part of this PR. Worth-keeping findings (a cause, a gotcha) go in the issue's Context. If it turns out much bigger than its size, or raises a design question nothing answers, stop and ask rather than growing the PR.

## 5. Check it

- Run `swift build` and `scripts/test.sh`.
- See anything visible running: `swift run Flyby` in the worktree, in a Terminal panel tab. Take a screenshot for the PR (`screencapture -l <windowid>` or `-R x,y,w,h`). Stop the tab when done.
- Read your own diff (`git diff origin/main...`) before the PR, or run the `code-review` skill at `low` on it. Fix what's real. Out-of-scope findings become notes in the PR, not fixes.
- Something you can't check? Say so in the PR rather than skipping it silently.

## 6. Docs, commit, PR

- Update the docs the change affects: README, `docs/`, CLAUDE.md if how to work here changed.
- Commit with Conventional Commits (`type(scope): summary`, imperative and lowercase, with the why in the body), then push.
- `gh pr create` with a Conventional Commits title. The body says what changed, how it was tested (with the screenshot), and `Closes #<N>`.
- **With ship**: `gh pr merge <PR> --squash --auto --delete-branch`.
- Report the PR link and what to try. **Don't merge** without ship or Bryon's word: `/shipit` does that.
