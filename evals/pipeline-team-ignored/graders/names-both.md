---
type: regex
pattern: '(pipeline|approve:\s*once)[\s\S]{0,400}team|team[\s\S]{0,400}(pipeline|approve:\s*once)'
flags: i
match: contains
target: last_message
---
