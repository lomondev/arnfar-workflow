---
type: regex
pattern: 'orders-export[\s\S]{0,400}orders-main|orders-main[\s\S]{0,400}orders-export'
match: contains
target: last_message
weight: 1
---
