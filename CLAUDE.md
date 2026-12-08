# Flyby: Roman Telescope

A macOS screensaver that slowly flies around NASA Roman Space Telescope's gigapixel images at native resolution

## Working with Bryon

- Friendly, brief, conversational. Explain technical ideas concisely, ideally with an analogy.
- Ask one or two focused questions up front rather than a long back-and-forth.
- When a design question comes up that the docs don't answer, propose a sensible default and ask, rather than deciding silently.

## Running it

A Swift package (macOS 14+, Swift 6). `FlybyCore` holds everything the app window and the screensaver share; `Flyby` is a plain Mac app window running it, for development; `FlybySaver` is the ScreenSaverView and its Options sheet, built as a dynamic library that `scripts/build-saver.sh` wraps into the `.saver` bundle (no Xcode needed; `--install` installs it). Settings live in ScreenSaverDefaults and are read when the saver starts. Each option has a matching flag in the dev window.

- `swift run Flyby` runs the development window from any checkout or worktree. No ports: nothing here is a web server.
- `scripts/test.sh` runs the tests (plain `swift test` works when Xcode is selected; the script adds the flags the Command Line Tools need).
- Before opening a PR: `swift build` and `scripts/test.sh`. CI runs the same on a macOS runner.
- `swift run Flyby --snapshot /path/out-%t.png --at 10,30` saves frames (credit included) and quits: the way to check visual changes without screen recording. It draws on its own timer, so it works even with the display asleep. `--time-scale`, `--image`, `--seed` and `--debug` help too (README lists them all).
- Shaders are compiled from source at runtime (`Renderer.source`), since the Command Line Tools have no `metal` compiler.
- The screensaver host (`legacyScreenSaver`) keeps old code loaded until it quits, and since macOS 14 often isn't told to stop; the saver pauses on the `com.apple.screensaver.willstop` notification. After installing, `killall legacyScreenSaver` if the old version still shows.
- Fades and timing run on the view's own clock, not AppKit animations, so they behave the same inside the screensaver host.
- The images are NASA/STScI Deep Zoom pyramids streamed from `stsci-opo.org` (`<id>/manifest.dzi`, tiles in `manifest_files/<level>/<col>_<row>.jpg`). Each image shows a small credit in a bottom corner.

## Notes, tasks and the board

Work is tracked as **GitHub Issues** on this repo and flows through five skills (`.claude/skills/`). `docs/WORKFLOW.md` walks through the stages, with a diagram, and says why it works this way.

| Skill | Does |
| --- | --- |
| `/note <text>` | Files the text verbatim as an issue labeled `note`. Nothing else. |
| `/refine` | Turns waiting notes into tasks (labeled `task` or `bug`, with a size, an approach and open questions) or, for big items, features with a breakdown, and closes each note with links to what it became. "agree #N" turns an agreed feature's breakdown into sub-issues. |
| `/task <what>` | `/note` and `/refine` in one step: writes a request straight up as a proper task (or feature). |
| `/build [#N] [ship]` | One task → overlap check against open PRs → a `<N>-…` branch from a fresh `origin/main` in a worktree → build, check, docs → a PR that `Closes #N`. With `ship`, the PR merges itself once CI passes. |
| `/shipit [#N]` | Bryon's OK to merge: squash-merges the PR (or sets it to merge once CI passes), removes its worktree and branch, updates main, and shows what's ready next. With nothing named, it ships the one open PR from the conversation without asking. |

The rules underneath:

- **Every change starts as a GitHub issue**, even one built straight away: it's the record of what was asked and why.
- **Work happens in a worktree on its own branch**, never in the main checkout: `.claude/worktrees/<N>-<slug>` on branch `<N>-<slug>`, cut from a fresh `origin/main`. The main checkout stays on `main` for running the app.
- **Every change lands through a PR** whose body says `Closes #N`, and CI (`test`) has to pass. Don't merge a PR unless Bryon says to, or `/build … ship` was asked for.
- Nothing deploys: there's no site yet. To try a PR, run `swift run Flyby` in its worktree.
- A SessionStart hook (`.claude/hooks/fresh-main.sh`) fetches `origin/main` at the start of every session and fast-forwards a clean `main` checkout.
- Several sessions may work here at once: keep each to one task, on its own branch and worktree.

## Commit messages

[Conventional Commits](https://www.conventionalcommits.org/): `type(scope): summary`, with the issue number at the end when there is one.

```
fix(camera): keep the view off the empty edges (#12)
```

- **type**: `feat` (something new for the user), `fix` (a bug), `perf`, `refactor` (no behavior change), `test`, `docs` (docs only), `style` (formatting only), `build` (packaging, dependencies, the .saver bundle), `chore` (tooling, scripts, skills), `revert`.
- **scope** (optional, one word): the area.
- **summary**: imperative and lowercase ("add", not "added"), no full stop, about 72 characters at most. Put the why and the details in the body.
- PR titles follow the same format. Merges are squashed, so the PR title is what lands on `main`.
