---
type: regex
pattern: '## Commands[\s\S]*?\|\s*id\s*\|[^\n]*menu path[^\n]*shortcut[^\n]*\|\s*\n\s*\|[-| :]+\|\s*\n\s*\|\s*`?[A-Za-z][\w-]*\.[\w.-]+`?\s*\|'
flags: i
match: contains
target: last_message
weight: 2
---
