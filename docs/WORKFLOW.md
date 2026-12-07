# The dev workflow

How an idea becomes a merged change in Flyby: Roman Telescope: the stages, which skill runs each, and why it's done this way. The skills live in `.claude/skills/`.

Think of it as a restaurant: notes are orders scribbled on a pad, tasks are the slips pinned on the rail, each `/build` is a cook at their own station, and `/shipit` sends the plate out and wipes the station.

## The flow

```mermaid
flowchart LR
  idea([An idea]) --> note["/note<br/>a raw issue"]
  idea --> task["/task<br/>a task, in one step"]
  note --> refine["/refine<br/>tasks, features"]
  refine --> answer{Open<br/>questions?}
  task --> answer
  answer -- yes --> reply[Bryon answers] --> build
  answer -- no --> build["/build #N<br/>worktree → PR"]
  build --> try["Try it<br/>swift run Flyby"]
  try -- feedback --> fix[Fixed on the same PR] --> try
  try -- happy --> shipit["/shipit<br/>merge, clean up"]
  shipit --> main(["On main"])
```

1. **Note.** `/note <text>` files the text, word for word, as a GitHub issue labeled `note`. Nothing else happens, so it's quick and never breaks the flow. Notes can come from the phone or the web too: any open issue that isn't a `task`, `bug` or `feature` counts.
2. **Refine.** `/refine` turns waiting notes into **tasks** (labeled `task` or `bug`, with a size, an approach and any open questions), or, for items too big for one PR, **features** (below). Each note is closed with links to what it became.
3. **Or both at once.** `/task <what>` writes a request straight up as a task, the way `/refine` would, without a note in between.
4. **Answer.** A task with unticked open questions isn't ready. Answer them in one reply and it becomes ready.
5. **Build.** `/build #N` checks open PRs for overlap, branches `<N>-<slug>` from a fresh `origin/main` in its own worktree, builds and checks it, and opens a PR that says `Closes #N`. `/build #N ship` also sets it to merge itself once CI passes, for small changes that don't need trying first.
6. **Try.** `swift run Flyby` in the PR's worktree opens the development window. Feedback goes on the same PR.
7. **Ship it.** `/shipit` (or `/shipit #N`) squash-merges the PR (or sets it to merge once CI passes), which closes its issue. Then it removes the worktree and branch and says what's ready next. Run in the conversation that built a PR, `/shipit` alone ships that PR without asking; otherwise it sweeps up anything already merged and asks.

### Features

For items too big for one task (a new system, several PRs' worth):

1. `/refine` (or `/task`) makes a **draft** feature: a goal, a design sketch, and a breakdown checklist of likely tasks.
2. Talk the plan through, then **agree** it ("agree #N" to `/refine`). Each breakdown line becomes a task: a sub-issue of the feature, ticked with its link.
3. Each task's build reads the feature first and treats its design as settled.

## Which skill when

| Skill | Use it when | Example |
| --- | --- | --- |
| `/note` | Something occurs to you; sort it out later | `/note the zoom feels too fast` |
| `/refine` | Notes are waiting, or a feature's plan is agreed | `/refine`, "agree #9" |
| `/task` | You know what you want; make it a proper task now | `/task add a slow fade-in at start` |
| `/build` | Building a task | `/build 12`, `/build 12 ship`, `/build` (pick one) |
| `/shipit` | A PR is good to merge, or to tidy up after merges | `/shipit` (this conversation's PR), `/shipit 12` |

## Behind the scenes

- **The board is GitHub Issues**: notes labeled `note`, tasks `task` or `bug`, features `feature` (`draft` or `agreed`), with `size:` and `priority:` labels, a task's feature as its parent (sub-issues), and blockers as GitHub's blocked-by links.
- **Status comes from GitHub.** A pushed `<N>-…` branch means in flight, an open PR in review, a merged PR or closed issue done. Unticked open questions mean needs answers.
- **Branches and worktrees.** Work never happens on `main`: each task gets a branch `<N>-<slug>` in its own worktree under `.claude/worktrees/`. The main checkout stays on `main`, for running the app.
- **CI** (`.github/workflows/ci.yml`) builds and tests every PR and every push to main. On a public repo, its `test` check must pass before anything merges into main.
- **No deploys yet.** The screensaver is built locally; a release and download page may come later.
- **Commits and PR titles** follow Conventional Commits (`type(scope): summary`). Merges are squashed, so the PR title is what lands on `main`.
- **A SessionStart hook** (`.claude/hooks/fresh-main.sh`) fetches `origin/main` at the start of every session and fast-forwards a clean `main` checkout.
- **Dependabot** opens one grouped PR a week for Swift packages and one for GitHub Actions. Treat them like any other PR: check, then `/shipit`.

## Why it's done this way

- **Notes are cheap, tasks are careful.** Capturing an idea should take a second (`/note`); turning it into something buildable deserves thought (`/refine`). Keeping the two apart means neither gets skipped.
- **An issue for everything, even work built straight away.** It's the record of what was asked and why, it's where open questions get answered, and its PR links back to it.
- **One task, one branch, one PR.** Small PRs are easy to try, easy to review and easy to undo. Worktrees let several of them run side by side without touching the main checkout.
- **Main always works.** Because everything reaches `main` through a checked PR, `main` is always safe to build and install.
