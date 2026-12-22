---
status: approved
---
# Brief: supplier-note

Resolved stack:
  runtime: Bun 1.2.19; framework: Elysia 1.4.9; orm: Drizzle 0.44.2 (postgres.js 3.4.7); shared: @arnfar-platform/shared 2.3.0

## Goal
Staff keep short notes on a supplier (a late delivery, a price promise) so that the next buyer sees them.

## Scope
- Add a note to a supplier.
- List the notes of a supplier, newest first, paged.
- Backend only: the screens come in a later feature.

## Out of scope
- Editing or deleting a note.
- Attachments.

## Constraints
- Rule: R1 a note body is 1 to 500 characters after trimming; an empty or longer body is refused with 422.
- Rule: R2 only a user with the permission `supplier.note.write` may add a note; the list needs `supplier.read`.
- Rule: R3 a note belongs to one company: a user never sees or adds a note for a supplier of another company; such a supplier id answers 404.
- Rule: R4 the list is ordered by created_at descending, then id descending; 20 per page by default, 100 at most.
- Data: about 2,000 notes per company per year, 300 companies; rows are kept and never deleted; a body may name a person; no financial or secret field.
- Grill: fired; rounds: 1; questions: 4; new rules: 2

## Prototype verdict
none

## Open questions
none
