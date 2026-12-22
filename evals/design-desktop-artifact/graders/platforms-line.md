---
type: regex
pattern: 'Platforms:[^\n]*web[^\n]*desktop[^\n]*;\s*primary:[^\n]*;\s*tokens:'
match: contains
target: last_message
weight: 2
---
