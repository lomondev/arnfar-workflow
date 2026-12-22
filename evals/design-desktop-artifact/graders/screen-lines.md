---
type: regex
pattern: 'Differs by platform:[\s\S]*?Reuses:[\s\S]*?Elements:[\s\S]*?States:[\s\S]*?Reference:[\s\S]*?Visual:[\s\S]*?Icons:[\s\S]*?Motion:[\s\S]*?Images:[\s\S]*?Effects:[\s\S]*?Accessibility:[\s\S]*?Responsive:'
match: contains
target: last_message
weight: 2
---
