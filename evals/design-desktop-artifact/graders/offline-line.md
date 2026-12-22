---
type: regex
pattern: '\n\s*-?\s*Offline(?: ?\([^()\n]{1,60}\))?:'
match: contains
target: last_message
weight: 1
---
