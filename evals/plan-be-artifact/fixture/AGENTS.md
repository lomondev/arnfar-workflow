# Project profile
project: clinic
Domain: business
Sector: clinic supplies
Database: postgres
repos:
  backend: { path: backend, verify: "bunx tsc --noEmit && bun test", note: "Bun + Elysia API" }
agents: [contract, database, backend]
conventions:
  - Backend shared helpers live in backend/src/lib and backend/src/core; a route file never defines a helper another route file imports.
  - Backend input validation: body, query and params are declared with Elysia t schemas on the route; no hand parsing in handlers.
  - Verify baseline (2026-12-20): 0 type errors, 3 tests pass.
