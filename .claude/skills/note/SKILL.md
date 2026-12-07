---
name: note
description: File a raw note about Flyby: Roman Telescope as a GitHub issue, word for word, for /refine to turn into proper tasks later. Use when Bryon types /note <text>, or in a session he's set aside for jotting notes.
---

# /note

Put Bryon's note on GitHub as an issue and do nothing else: no investigating, no code, no rewording, no opinions unless asked. `/refine` turns notes into well-formed tasks later. (For a request he wants written up as a proper task straight away, that's `/task`.)

1. Take the text after `/note` exactly as written, typos and all. If it spans several lines, keep them.
2. File it, the note itself as the body, through stdin so quotes and newlines survive:
   ```sh
   gh issue create --label note --title "<the note's first line, cut at about 70 characters>" --body-file - <<'NOTE'
   <the note>
   NOTE
   ```
   The title is only the note's own opening words. Don't summarize or improve them.
3. If he attached a screenshot, say in your reply that it can be dragged onto the new issue on github.com. Don't upload it yourself.
4. Reply with one short line: "Noted as #14 (3 waiting for /refine)." Count waiting notes with `gh issue list --label note --state open --json number --jq length`.

Notes can also be filed straight on GitHub, from the phone app or the web (the "Note" issue template). Any open issue that isn't a `task`, `bug` or `feature` counts as a note for `/refine`.

In a note-taking session (he said so, or it's been only `/note`s so far), treat any plain message that reads like an observation or an idea as a note, without needing `/note`. Ask only if it's genuinely unclear whether he's noting something or asking you.
