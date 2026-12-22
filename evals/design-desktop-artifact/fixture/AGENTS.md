# Project profile
project: fieldsales
Domain: business
Sector: field sales
repos:
  backend:  { path: backend, verify: "bunx tsc --noEmit && bun test" }
  frontend: { path: web, verify: "bunx tsc --noEmit", note: "staff back office; Next 16 + Untitled UI" }
  desktop:  { path: desktop, verify: "bunx tsc --noEmit", note: "staff back office; Tauri 2, bundled" }
agents: [designer, contract, database, backend, frontend, desktop]
conventions:
  - Frontend: before writing a component, search web/src/shared/components; do not import from another feature's folder.
  - The desktop app bundles the static export of web/: its screens are the web screens, its shell is desktop/src-tauri.
