---
type: regex
pattern: 'work-tree\.sh\s+sync\b[\s\S]{0,4000}work-tree\.sh\s+integrate\b'
match: contains
target: last_message
weight: 1
---
