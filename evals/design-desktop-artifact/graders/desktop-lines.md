---
type: regex
pattern: 'Responsive:[\s\S]*?\n\s*-?\s*Keys:[\s\S]*?\n\s*-?\s*Window:[\s\S]*?\n\s*-?\s*Menus:'
match: contains
target: last_message
weight: 2
---
