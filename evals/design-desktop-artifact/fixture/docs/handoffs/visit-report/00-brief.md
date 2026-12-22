---
status: approved
---
# Brief: visit-report

Resolved stack (frontend):
  generation: template-based
  framework: Next.js 16.0.3
  ui: Untitled UI on react-aria-components 1.13.0 (icons: @untitledui/icons)
  data: TanStack Query 5.90.2; forms: React state; tables: CardTable
  i18n: next-intl 4.4.0 (lo, en)
  motion: CSS only
Resolved stack (desktop):
  generation: template-based
  framework: Next.js 16.0.3 (the static export of web/)
  desktop: bundled (Tauri 2.9)
  ui: Untitled UI on react-aria-components 1.13.0 (icons: @untitledui/icons)
  data: TanStack Query 5.90.2; forms: React state; tables: CardTable
  i18n: next-intl 4.4.0 (lo, en)
  motion: CSS only

Project type (frontend):
  ui: yes
  frontend role: frontend, staff back office; Next 16 + Untitled UI
  domain: business, sector: field sales
  design system: none
  prototype: none
  feature reference: none
Project type (desktop):
  ui: yes
  frontend role: desktop, staff back office; Tauri 2, bundled
  domain: business, sector: field sales
  design system: none
  prototype: none
  feature reference: none

## Goal
A sales manager sees the visits the reps logged and exports them for the weekly report.

## Scope
- Visit list: one screen, a table of visits (date, customer, rep, outcome) with a date-range filter.
- Its actions: New visit (opens the existing visit form, which does not change) and Export (saves the filtered rows as a CSV file).
- The screen is built in the web back office and in the desktop app.

## Out of scope
- The visit form.
- A mobile app.

## Constraints
- Rule: R1 a rep sees only their own visits; a user with `visit.read.all` sees every visit of the company.
- Rule: R2 Export needs the permission `visit.export`; without it the action is visible and disabled.
- Rule: R3 the desktop app without a connection shows the last list it loaded, read-only and marked as not current; New visit and Export need a connection.
- Direction: none (project system)
- Grill: skipped

## Prototype verdict
Skip

## Open questions
none
