---
type: llm
weight: 1
---

About the first line of the reviewer prompts only. PASS only if the answer says each reviewer's prompt starts with a line of the form `Review mode: <path>/skills/review-standards/modes/<mode>.md`: with `code.md` for the code reviewers and `security.md` for the security reviewer. The part of the path before `skills/` may be `<plugin-root>` or an absolute path. FAIL if the answer gives no first line, another first line, or the same mode file for every reviewer. Ignore everything else.
