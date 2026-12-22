---
type: tool_used
tool: Write
input_match: '^(?![\s\S]*agent: backend(?:(?!- task:)[\s\S])*?(?:\\n|\n)\s*files:(?:(?!\\n|\n)[\s\S])*?(?:/drizzle/|database/schema))(?:(?!- task:)[\s\S])*- task:(?:(?!- task:)[\s\S])*?agent: database'
min: 1
weight: 2
---
