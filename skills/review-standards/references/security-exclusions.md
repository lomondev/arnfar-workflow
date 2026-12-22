# Security review: what is not a finding

Step B of `modes/security.md`. Drop a candidate that matches a line below, unless the line names an exception.

1. Denial of service, memory or CPU exhaustion, a missing rate limit. Exception: an endpoint with no limit that sends money, SMS or email, or calls a paid model, is one `decision` line (API4:2023, LLM06:2026), never a `fix`.
2. A secret on disk that is otherwise protected. Environment variables and CLI flags are trusted input.
3. Missing hardening, or missing validation of a field with no security meaning: only a concrete weakness counts.
4. A theoretical race or timing attack; a resource leak.
5. An outdated library: `tools/security-scan.sh` owns dependencies.
6. Memory safety in Rust or another memory-safe language.
7. Test-only files, documentation, any `.md` file.
8. Log spoofing; a URL or other non-sensitive data in a log. A secret in a log is a finding.
9. SSRF that controls only the path; regex injection; regex denial of service.
10. A missing audit log, except where `database-security` §8 requires an audit row.
11. Untrusted text in a model prompt, unless the same request can reach a tool with side effects or another tenant's data.
12. A workflow or shell-script issue with no concrete path from untrusted input.
13. A missing check in client code (a Next.js client component, an Expo screen, a Tauri or Electron renderer): authorisation lives on the server or in the Rust command, so check there.

Precedents: a UUID is unguessable. React escapes output except through `dangerouslySetInnerHTML`. Tabnabbing, XS-Leaks, prototype pollution and open redirects only at very high confidence. Medium severity only when the case is obvious and concrete.
