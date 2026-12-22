# Plan: backend, supplier-note

Project: clinic
Resolved stack: Bun 1.2.19, Elysia 1.4.9, Drizzle 0.44.2 (postgres.js 3.4.7), @arnfar-platform/shared 2.3.0
Skills loaded:
- __PLUGIN_ROOT__/skills/backend-standard/SKILL.md
- __PLUGIN_ROOT__/skills/database-security/SKILL.md
- __PLUGIN_ROOT__/skills/backend-postgres/SKILL.md (header only)
- __PLUGIN_ROOT__/skills/database-design/SKILL.md (header only)
- __PLUGIN_ROOT__/skills/backend-crud/SKILL.md (header only)
- __PLUGIN_ROOT__/skills/backend-request-response/SKILL.md (header only)
- __PLUGIN_ROOT__/skills/backend-error-validation/SKILL.md (header only)
- __PLUGIN_ROOT__/skills/backend-auth/SKILL.md (header only)
Version gaps: none (the chosen skills target Elysia 1.4 and Drizzle 0.44; the repo has 1.4.9 and 0.44.2)
Execution: sub-agent (4 tasks)
Invariants:
- Every query on `supplier_note` filters by `company_id`, taken from the signed-in user.
- A supplier of another company answers 404, never 403.
Baseline: 0 type errors, 3 tests pass (`AGENTS.md`, 2026-12-20)
Notes: plan-notes.md

## Tasks

- task: supplier_note table and migration
  id: be-1
  agent: database
  model: sonnet (new table that copies supplier)
  depends-on: 02-contract.md approved
  skills: __PLUGIN_ROOT__/skills/backend-standard/SKILL.md, __PLUGIN_ROOT__/skills/database-security/SKILL.md, __PLUGIN_ROOT__/skills/backend-postgres/SKILL.md
  references: none
  files: backend/src/database/schema/tables/supplierNote.ts (new), backend/src/database/schema/index.ts, backend/drizzle/0001_supplier_note.sql (generated)
  touch: supplierNote.ts: new: supplierNote, SupplierNoteRow; index.ts: new: export line
  read-also: backend/src/database/schema/tables/supplier.ts, backend/drizzle/0000_init.sql
  reuse: none: a table definition, no shared helper applies
  inputs: 00-brief.md, 02-contract.md
  tests: none: schema only, no branching logic
  review: yes (migration)
  probe: yes (migration)
  done-when: the migration is generated once, `bunx tsc --noEmit && bun test` shows no new failure against the baseline, and 03-db-done.md lists the table and `Migrations to run`

- task: Supplier note domain model and repository
  id: be-2
  agent: backend
  model: opus (tenant scoping in the repository)
  depends-on: be-1
  skills: __PLUGIN_ROOT__/skills/backend-standard/SKILL.md, __PLUGIN_ROOT__/skills/database-security/SKILL.md, __PLUGIN_ROOT__/skills/backend-postgres/SKILL.md, __PLUGIN_ROOT__/skills/backend-request-response/SKILL.md
  references: none
  files: backend/src/domain/entities/SupplierNote.ts (new), backend/src/domain/repositories/SupplierNoteRepository.ts (new), backend/src/infrastructure/repositories/DrizzleSupplierNoteRepository.ts (new), backend/src/application/dto/SupplierNoteDto.ts (new), backend/src/domain/entities/SupplierNote.test.ts (new)
  touch: SupplierNote.ts: new: SupplierNote; SupplierNoteRepository.ts: new: SupplierNoteRepository; DrizzleSupplierNoteRepository.ts: new: DrizzleSupplierNoteRepository; SupplierNoteDto.ts: new: SupplierNoteDto, toSupplierNoteDto
  read-also: backend/src/domain/entities/Supplier.ts, backend/src/infrastructure/repositories/DrizzleSupplierRepository.ts, backend/src/application/dto/SupplierDto.ts
  reuse: use ValidationError (backend/src/core/errors/AppError.ts); use Page (backend/src/lib/pagedList.ts)
  inputs: 00-brief.md, 02-contract.md, 03-db-done.md
  tests: backend/src/domain/entities/SupplierNote.test.ts: body trimmed, empty and 501 characters refused; covers: R1
  review: yes (tenant scoping: every repository query filters by company)
  probe: no
  done-when: `bunx tsc --noEmit && bun test` shows no new failure against the baseline, the tests above pass, the Standards check of backend-standard passes, and each `reuse:` decision is honored

- task: Add a note to a supplier
  id: be-3
  agent: backend
  model: opus (permission check)
  depends-on: be-1, be-2
  skills: __PLUGIN_ROOT__/skills/backend-standard/SKILL.md, __PLUGIN_ROOT__/skills/database-security/SKILL.md, __PLUGIN_ROOT__/skills/backend-crud/SKILL.md, __PLUGIN_ROOT__/skills/backend-request-response/SKILL.md, __PLUGIN_ROOT__/skills/backend-error-validation/SKILL.md, __PLUGIN_ROOT__/skills/backend-auth/SKILL.md
  references: none
  files: backend/src/application/usecases/AddSupplierNoteUseCase.ts (new), backend/src/application/usecases/AddSupplierNoteUseCase.test.ts (new), backend/src/presentation/controllers/SupplierNoteController.ts (new), backend/src/presentation/routes/supplierNoteRoutes.ts (new), backend/src/presentation/validation/supplierNoteSchemas.ts (new), backend/drizzle/0002_supplier_note_created_idx.sql (new), backend/src/index.ts
  touch: AddSupplierNoteUseCase.ts: new: AddSupplierNoteUseCase; SupplierNoteController.ts: new: SupplierNoteController; supplierNoteRoutes.ts: new: supplierNoteRoutes; supplierNoteSchemas.ts: new: addSupplierNoteBody, supplierNoteParams; index.ts: supplierRoutes (~L6-13, one wiring line)
  read-also: backend/src/presentation/routes/supplierRoutes.ts, backend/src/presentation/controllers/SupplierController.ts, backend/src/domain/repositories/SupplierRepository.ts
  reuse: use requirePermission (backend/src/presentation/middleware/requirePermission.ts); use NotFoundError (backend/src/core/errors/AppError.ts)
  inputs: 00-brief.md, 02-contract.md, 03-db-done.md
  tests: backend/src/application/usecases/AddSupplierNoteUseCase.test.ts: table-driven, with and without the permission, own and other company's supplier, body at 0, 1, 500 and 501 characters; covers: R1, R2, R3
  review: yes (permission check)
  probe: no
  done-when: `bunx tsc --noEmit && bun test` shows no new failure against the baseline, the tests above pass, the Standards check of backend-standard passes, and each `reuse:` decision is honored

- task: List the notes of a supplier
  id: be-4
  agent: backend
  model: sonnet (list slice, copies suppliers)
  depends-on: be-1, be-3
  skills: __PLUGIN_ROOT__/skills/backend-standard/SKILL.md, __PLUGIN_ROOT__/skills/database-security/SKILL.md, __PLUGIN_ROOT__/skills/backend-crud/SKILL.md, __PLUGIN_ROOT__/skills/backend-request-response/SKILL.md, __PLUGIN_ROOT__/skills/backend-auth/SKILL.md
  references: none
  files: backend/src/application/usecases/ListSupplierNotesUseCase.ts (new), backend/src/application/usecases/ListSupplierNotesUseCase.test.ts (new), backend/src/presentation/controllers/SupplierNoteController.ts, backend/src/presentation/routes/supplierNoteRoutes.ts, backend/src/presentation/validation/supplierNoteSchemas.ts
  touch: ListSupplierNotesUseCase.ts: new: ListSupplierNotesUseCase; SupplierNoteController.ts: new: list; supplierNoteRoutes.ts: supplierNoteRoutes gets a GET route that reads page and pageSize from the query string, checks the permission supplier.read first, answers 404 with the code NOT_FOUND when the supplier belongs to another company, sorts the rows by created_at descending and then by id descending, and returns 20 rows per page unless pageSize says otherwise, never more than 100; supplierNoteSchemas.ts: new: listSupplierNotesQuery
  read-also: backend/src/application/usecases/ListSuppliersUseCase.ts, backend/src/application/usecases/ListSuppliersUseCase.test.ts
  reuse: use toPage, pagedList (backend/src/lib/pagedList.ts); use requirePermission (backend/src/presentation/middleware/requirePermission.ts)
  inputs: 00-brief.md, 02-contract.md, 03-db-done.md
  tests: backend/src/application/usecases/ListSupplierNotesUseCase.test.ts: table-driven, order newest first, page size default 20 and cap 100, a user without `supplier.read` is refused, other company's supplier answers 404; covers: R2, R3, R4
  review: no
  probe: no
  done-when: `bunx tsc --noEmit && bun test` shows no new failure against the baseline, the tests above pass, the Standards check of backend-standard passes, and each `reuse:` decision is honored
