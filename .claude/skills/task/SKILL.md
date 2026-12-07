---
name: task
description: Turn a request for Flyby: Roman Telescope straight into a solid GitHub task (or a feature with a breakdown), in one step, as /note followed by /refine would. Use when Bryon types /task <what>, or asks to "make a ticket", "file a task" or "write this up" for something he wants built.
---

# /task

`/note` files a raw note, and `/refine` later turns notes into tasks. `/task` does both at once for one request: no note issue, just a well-formed task that `/build` can pick up. It doesn't build anything.

1. **Already tracked?** Search before filing: `gh issue list --state open --search "<key words>"`. If an open task or feature covers it, add this request to that issue (edit its body, then comment "Also asked: …") rather than filing a duplicate, and say which.
2. **Understand it** just enough to write it up well. Read CLAUDE.md and the likely area (a grep or two). Keep it light: `/build` does the real investigation.
3. **Write it** exactly as `/refine` writes tasks and features (`.claude/skills/refine/SKILL.md`, steps 3 and 4):
   - one PR's worth → a `task` (or `bug`) with Problem (quoting Bryon's request), Context, Approach and Open questions, plus a `size:` label and any `area:` labels or blocked-by links
   - several PRs' worth → a `feature` labeled `draft`, with Goal, Design, a Breakdown and Open questions. Its tasks come once he agrees it ("agree #N").
   - several unrelated things in one request → one task each
4. **Report** in a line or two: the issue number, title and size, then any open questions, numbered. A task with no open questions is ready: offer `/build #N`.
