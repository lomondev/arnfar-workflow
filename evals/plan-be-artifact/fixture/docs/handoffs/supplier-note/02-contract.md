---
status: approved
---
# Contract: supplier-note

## Conventions applied
- JSON field naming: camelCase (source: backend/src/application/dto/SupplierDto.ts)
- Envelope: a list answers `{ data, page, pageSize, total }` (backend/src/lib/pagedList.ts); a single row answers the object itself
- Auth: the platform session, through `serviceAuth` of @arnfar-platform/shared; the company comes from the signed-in user, never from the request

## Endpoints
### POST /suppliers/:supplierId/notes
- Purpose: add a note to a supplier
- Who: a user with `supplier.note.write`, for a supplier of the user's own company
- Query/params: supplierId: uuid, required
- Request body:
  ```json
  { "body": "Delivery was 3 days late in November." }
  ```
- Success response (201):
  ```json
  { "id": "uuid", "supplierId": "uuid", "body": "string", "createdBy": "uuid", "createdAt": "2026-12-20T03:00:00.000Z" }
  ```
- Errors:
  | Status | When | Body |
  |---|---|---|
  | 403 | the user lacks `supplier.note.write` | `{ "code": "FORBIDDEN" }` |
  | 404 | no supplier with this id in the user's company | `{ "code": "NOT_FOUND" }` |
  | 422 | body is empty after trimming or longer than 500 characters | `{ "code": "VALIDATION" }` |
- Pagination/filters: none

### GET /suppliers/:supplierId/notes
- Purpose: list the notes of a supplier, newest first
- Who: a user with `supplier.read`, for a supplier of the user's own company
- Query/params: supplierId: uuid, required; page: number, optional (default 1); pageSize: number, optional (default 20, at most 100)
- Request body: none
- Success response (200):
  ```json
  { "data": [ { "id": "uuid", "supplierId": "uuid", "body": "string", "createdBy": "uuid", "createdAt": "2026-12-20T03:00:00.000Z" } ], "page": 1, "pageSize": 20, "total": 1 }
  ```
- Errors:
  | Status | When | Body |
  |---|---|---|
  | 403 | the user lacks `supplier.read` | `{ "code": "FORBIDDEN" }` |
  | 404 | no supplier with this id in the user's company | `{ "code": "NOT_FOUND" }` |
- Pagination/filters: page, pageSize; order createdAt descending, then id descending

## Shared types
- `SupplierNoteDto`: `{ id, supplierId, body, createdBy, createdAt }`

## Open questions
- none
