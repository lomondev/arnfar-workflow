# Security checklist: model calls and agents

Read when the platform list has `llm`: the change imports a model SDK or calls a model endpoint. (S) = `tools/security-scan.sh` greps it, under the rule named in brackets: judge its line, do not grep again. (R) = the reviewer checks it. `decision` = one line for the user, never a `fix`.

1. (S+R) [`public-env-secret`, `public-env-key`, `provider-key`, `secret-literal`] the provider key is read only on the server: never behind `NEXT_PUBLIC_` or `EXPO_PUBLIC_`, never in a Tauri or Electron frontend. LLM02:2026
2. (R) untrusted text (user input, retrieved documents, tool results, web pages) goes in the user or tool role between delimiters, never joined into the system prompt as instructions. LLM01:2026, ASI01
3. (R) model output is untrusted input: no `dangerouslySetInnerHTML`, SQL text, shell command, `eval`, file path or fetch URL is built from it without the validation any other input gets. LLM10:2026
4. (R) each tool enforces the caller's tenant and permission inside the tool, with the identity of the request and not a service account. LLM03:2026, ASI03
5. (R) a tool that deletes, sends a message outside or moves money needs a human confirmation step. LLM03:2026, ASI09
6. (R) retrieval filters by tenant in the query itself, not after the results come back. LLM09:2026
7. (R) no secret, key or authorisation rule lives only in the system prompt. LLM08:2026
8. (`decision`, never a `fix`) `max_tokens`, an iteration cap, a timeout and a quota per user are set. LLM06:2026
9. (R) what untrusted input writes to memory or a vector store is attributed to its source and cannot overwrite instructions. ASI06, LLM05:2026
10. (R) the model, MCP servers and agent plugins are fixed to a version in config, not taken as whatever is latest at run time. LLM04:2026, ASI04

Checks 2 and 7 are reported only with a concrete path from the untrusted text to a tool with side effects or to another tenant's data (`security-exclusions.md` line 11). A prompt that merely contains user text is not a finding.
