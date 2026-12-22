# Security review: standards and the ids a finding cites

Cite the id exactly as the last column writes it. Re-check every row at each release: an edition that changes renumbers its ids.

| Standard | Version | Date | Source | Ids |
|---|---|---|---|---|
| OWASP Top 10 | 2025 | the site gives none: check before quoting one | top10.owasp.org/2025 | A01:2025 Broken Access Control (includes SSRF), A02:2025 Security Misconfiguration, A03:2025 Software Supply Chain Failures, A04:2025 Cryptographic Failures, A05:2025 Injection, A06:2025 Insecure Design, A07:2025 Authentication Failures, A08:2025 Software or Data Integrity Failures, A09:2025 Security Logging and Alerting Failures, A10:2025 Mishandling of Exceptional Conditions |
| OWASP API Security Top 10 | 2023 | 2023 | api-security.owasp.org/editions/2023/en/0x11-t10 | API1:2023, API2:2023, API3:2023, API4:2023, API5:2023, API6:2023, API7:2023, API8:2023, API9:2023, API10:2023 (titles: read the page) |
| OWASP ASVS | 5.0.0 | May 2025 | github.com/OWASP/ASVS | `ASVS V1` to `ASVS V17` by chapter. Target: L1 on every diff, L2 for auth, money and tenant code |
| OWASP MASVS (with MASTG 2.0.0) | 2.1.0 | check the release page | mas.owasp.org/MASVS | MASVS-STORAGE-1, MASVS-STORAGE-2, MASVS-NETWORK-1, MASVS-NETWORK-2, MASVS-PLATFORM-1, MASVS-PLATFORM-2, MASVS-AUTH-1, MASVS-AUTH-2, MASVS-AUTH-3. Control text was confirmed for STORAGE-1, NETWORK-2 and PLATFORM-1 only: read the others on the site before quoting them |
| OWASP GenAI LLM Top 10 | 2026 | 2026-08-04 | genai.owasp.org/resource/owasp-genai-llm-top-10-2026/ | LLM01:2026 Prompt Injection, LLM02:2026 Sensitive Information Disclosure, LLM03:2026 Excessive Agency, LLM04:2026 Supply Chain, LLM05:2026 Data and Model Poisoning, LLM06:2026 Unbounded Consumption, LLM07:2026 Misinformation, LLM08:2026 Hidden Context Exposure, LLM09:2026 Vector and Embedding Weaknesses, LLM10:2026 Improper Output Handling |
| OWASP Top 10 for Agentic Applications | 2026 | 2025-12-09 | genai.owasp.org/top-10-for-agentic-applications-2026/ | ASI01 Agent Goal Hijack, ASI02 Tool Misuse and Exploitation, ASI03 Identity and Privilege Abuse, ASI04 Agentic Supply Chain Vulnerabilities, ASI05 Unexpected Code Execution, ASI06 Memory and Context Poisoning, ASI07 Insecure Inter-Agent Communication, ASI08 Cascading Failures, ASI09 Human-Agent Trust Exploitation, ASI10 Rogue Agents |
| CWE | current list | - | MITRE CWE | `CWE-<n>`, the most specific entry; `CWE-?` when unsure |
| Tauri security docs | Tauri 2 | read 2026-12-22 | v2.tauri.app/security/ | `Tauri: <page>` (capabilities, scope, csp, isolation, updater) |
| Electron security tutorial and fuses | docs of v45.8.2 | read 2026-12-22 | electronjs.org/docs/latest/tutorial/security | `Electron #<n>`, the number of its recommendation; `Electron fuses` |
| Next.js guides | data-security 2026-11-11, content-security-policy 2026-11-16 | as given | nextjs.org/docs/app/guides/data-security | `Next: data-security`, `Next: content-security-policy` |
| React Native security | 0.89 | read 2026-12-22 | reactnative.dev/docs/security | `RN: security` |
| Expo docs | SDK 58 | read 2026-12-22 | docs.expo.dev | `Expo: <page>` (SecureStore, environment-variables, code-signing, linking) |
| Bun install and lifecycle docs | current | read 2026-12-22 | bun.com/docs/pm/cli/install | `Bun: install`, `Bun: lifecycle` |
| GitHub Actions secure use | current | read 2026-12-22 | docs.github.com/en/actions/reference/security/secure-use | `GitHub: secure-use` |
| SLSA | v1.2 | - | slsa.dev/spec | `SLSA v1.2` (its levels were not confirmed: read the spec before naming one) |
