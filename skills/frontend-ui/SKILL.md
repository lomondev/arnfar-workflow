---
name: frontend-ui
description: >-
  Building screens in template-based Arnfar Next.js frontends (Untitled UI, react-aria, Tailwind v4, theme.css tokens). Use when building or restyling a component, page, form, table, dialog, sonner toast or state, or on "make this look right", "add a form", "build the list page". Not Next 15 modules.
---

# UI (Untitled UI + react-aria + Tailwind v4)

Read `frontend-standard` first and the repo's `frontend/CLAUDE.md` (its component reference wins). Look for an existing component before writing one: `src/shared/components/ui/`, `src/shared/components/layout/`, then the nearest feature. Design choices come from `ui-design`; this skill is how to build them here. Older Next 15 modules (react-hook-form, TanStack Table) follow their own components.

## 1. Imports

- App components from `@/shared/components/ui/<name>` and `@/shared/components/layout/<Name>`. The Untitled UI originals under `src/components/{base,application,foundations}` are wrapped there; import the wrapper, not the original.
- react-aria primitives with the `Aria` prefix: `import { Button as AriaButton } from "react-aria-components"`.
- Icons: `import { Plus, Trash01 } from "@untitledui/icons"`, passed by reference (`iconLeading={Plus}`), sized `size-4`/`size-5`, `aria-hidden` when decorative.
- Class merging through the repo's `cn` (`@/shared/utils/cn`).

## 2. Tokens

| Use | Classes | Never |
|---|---|---|
| Text | `text-primary`, `text-secondary`, `text-tertiary`, `text-quaternary`, `text-disabled`, `text-error-primary`, `text-success-primary`, `text-brand-secondary` | `text-gray-900`, hex |
| Borders | `border-primary` (inputs), `border-secondary` (cards, tables), `border-tertiary` | `border-gray-200` |
| Icons | `fg-primary` … `fg-quaternary`, `fg-brand-primary`, `fg-error-primary` | |
| Backgrounds | `bg-primary`, `bg-secondary`, `bg-tertiary`, `bg-brand-solid`, `bg-error-primary` | `bg-white` |
| Layers | `z-header`, `z-sidebar`, `z-dropdown`, `z-popover`, `z-modal`, `z-modal-popover`, `z-blocking` | `z-50`, `z-[999]` |
| Small text | `text-2xs`, `text-3xs`, `text-4xs` | `text-[10px]` |
| Widths | spacing scale (`w-64`, `max-w-5xl`) | `w-[312px]` |

Type scale: page title `text-2xl font-semibold` (only through `PageHeader`), section `text-lg font-semibold`, card `text-base font-semibold`, body `text-sm`, caption `text-xs`. Dark mode works by itself when only tokens are used (the `dark-mode` class on `<html>`); a `dark:` variant is a smell. Motion: `transition duration-100 ease-linear`.

## 3. Page shell

```tsx
"use client";

import { useTranslations } from "next-intl";
import { Plus } from "@untitledui/icons";
import { PageHeader } from "@/shared/components/layout/PageHeader";
import { useSetBreadcrumbs } from "@/shared/components/layout/breadcrumb-bar";
import { Button } from "@/shared/components/ui/button";
import { PermissionGate } from "@/features/template/menu/components/permission-gate";

export default function ExpenseClaimsPage() {
  const t = useTranslations("expenseClaims");
  useSetBreadcrumbs([{ label: t("breadcrumb") }]);
  return (
    <div className="mx-auto max-w-5xl p-6">
      <PageHeader
        title={t("list.title")}
        description={t("list.description")}
        actions={
          <PermissionGate permission="hr:expense-claims:create">
            <Button size="xs" iconLeading={Plus} href="/expense-claims/new">{t("list.create")}</Button>
          </PermissionGate>
        }
      />
      <ExpenseClaimTable />
    </div>
  );
}
```

Check `useSetBreadcrumbs`'s item shape and the page width of sibling pages in the repo (`acc-arnfar-center` pages are wider and put actions in a `PageToolbar`, not in the breadcrumb bar).

## 4. States

| State | Component |
|---|---|
| Page loading | the skeleton of the page's shape (`shared/components/skeleton`, `loading.tsx`) |
| Inline busy (a button, a row) | `Spinner`, or the `Button`'s loading prop |
| Empty | `EmptyState` with a translated title and the create action when allowed |
| Error | `ErrorState` with translated `title`, `description`, `retryLabel` (its defaults are English) and `onRetry={refetch}` |
| Status | `StatusBadge`, `ActiveBadge`, `PlanTierBadge`; one status, one color everywhere; "no access" is neutral, not red |
| Result of an action | `toast.success` / `toast.error` from `sonner` with a translated message |

## 5. Forms (no form library)

Template-based repos use React state and the kit's fields; do not add react-hook-form, TanStack Form or zod.

```tsx
"use client";

import { useState, type FormEvent } from "react";
import { useTranslations } from "next-intl";
import { Input } from "@/shared/components/ui/input";
import { Button } from "@/shared/components/ui/button";
import { ApiError } from "@/core/http/apiClient";
import { useFormat } from "@/core/config/display-settings-provider";
import { useCreateExpenseClaim } from "../hooks/use-expense-claims";

type Fields = { amount: string; claimDate: string; description: string };
type FieldErrors = Partial<Record<keyof Fields, string>>;

export function ExpenseClaimForm({ employeeId, onDone }: { employeeId: string; onDone: () => void }) {
  const t = useTranslations("expenseClaims.form");
  const { parseAmountInput } = useFormat();
  const create = useCreateExpenseClaim();
  const [fields, setFields] = useState<Fields>({ amount: "", claimDate: "", description: "" });
  const [errors, setErrors] = useState<FieldErrors>({});

  function validate(): FieldErrors {
    const e: FieldErrors = {};
    const amount = Number(parseAmountInput(fields.amount));
    if (!Number.isInteger(amount) || amount <= 0) e.amount = t("errors.amountWholeKip");
    if (!fields.claimDate) e.claimDate = t("errors.dateRequired");
    return e;
  }

  async function onSubmit(ev: FormEvent<HTMLFormElement>) {
    ev.preventDefault();
    const e = validate();
    setErrors(e);
    if (Object.keys(e).length > 0) return;
    try {
      await create.mutateAsync({
        employeeId,
        amountLak: Number(parseAmountInput(fields.amount)),
        claimDate: fields.claimDate,
        description: fields.description || undefined,
      });
      onDone();
    } catch (err) {
      if (err instanceof ApiError && err.status === 422) setErrors({ amount: t("errors.rejected") });
    }
  }

  return (
    <form onSubmit={onSubmit} noValidate className="flex flex-col gap-4">
      <Input
        size="xs"
        label={t("amountLabel")}
        inputMode="numeric"
        value={fields.amount}
        onChange={(v: string) => setFields((f) => ({ ...f, amount: v }))}
        isInvalid={!!errors.amount}
        hint={errors.amount}
        isRequired
      />
      {/* claimDate with the kit's DateField, description with TextArea */}
      <Button size="xs" type="submit" isDisabled={create.isPending}>{t("save")}</Button>
    </form>
  );
}
```

`formatAmountInput` / `parseAmountInput` (typed text ↔ raw amount string such as `"1500000"`) are on `useFormat()` in `acc-arnfar-center`; the template's `useFormat()` has only `formatNumber` and `formatCurrency`, so a repo without them adds the pair once to its display settings (copied from `acc-arnfar-center`), never inside a form. Check the `Input` props (`onChange` value, `hint`, `isInvalid`) and the date field in the repo before copying. Rules:
- Validate on submit (and on blur for long forms); the message sits under the field (`hint` + `isInvalid`), the first invalid field gets focus.
- The backend validates again: map a 422's field details to the fields, a 409 to the "changed by someone else" message.
- Amount inputs through `formatAmountInput`/`parseAmountInput` (thousand separators, LAK whole kip); never `parseFloat` on a formatted string.
- Every field has a visible label; required fields are marked; the submit is disabled while pending.
- Leaving a dirty form asks first.

## 6. Tables

`CardTable<T>` (`shared/components/ui/card-table.tsx`) with `CardTableColumn<T>` (`id`, `label`, `render`, `align: "right"` for amounts, `sortField`), column visibility, order and pinning state as the repo's list pages keep it (`acc-arnfar-center` adds column filters and `row-actions-button`).
- Paging and sorting on the server (`limit`/`offset`, an allowlisted sort field), with `keepPreviousData`.
- Amounts right-aligned with tabular figures, formatted by `useFormat`; dates by `useFormat`; statuses by `StatusBadge`.
- Row actions in one menu at the end of the row, with an `aria-label` that names the row.
- On phones the table scrolls horizontally inside its card (`overflow-x-auto`) or the repo's card layout takes over; the page never scrolls sideways.

## 7. Modals and confirmation

`Modal` from `@/shared/components/ui/modal` (`isOpen`, `onClose`, `title`, `size`, `footer`). Destructive or irreversible actions (void, post, delete) confirm in a modal that names the record and the consequence; the confirm button shows the busy state and the modal stays open on error.

## 8. Accessibility and responsive

- Keep the global focus ring; never `outline-none` without a replacement.
- Icon-only buttons: `aria-label` (translated). Custom switches: `role="switch"` + `aria-checked`. Closed overlays that stay mounted: `inert`.
- Mobile first; no bare `grid-cols-N` (start at one column); check at 375 px and in Lao (`ui-audit`).

## 9. Checklist

- [ ] Existing component reused; imports from `shared/components/ui` and `layout`, not the Untitled UI originals; react-aria imports carry the `Aria` prefix; icons from `@untitledui/icons`, `aria-hidden` when decorative; classes merged with `cn` (section 1)
- [ ] Only semantic tokens; no hex, `text-gray-*`, `bg-white`, arbitrary z-index, `text-[..]`, `w-[..]`, `dark:` (section 2)
- [ ] `size="xs"` on controls and buttons (sections 3, 5)
- [ ] `PageHeader` (the only page title) + breadcrumbs; a skeleton for page loading and `Spinner` only inline; empty and error states translated, `ErrorState` with `onRetry`; toasts translated (sections 3, 4)
- [ ] A status goes through `StatusBadge`, one color per status; "no access" is neutral, not red (section 4)
- [ ] Forms: no form library and no zod; labels, required marks, field errors under the field (`hint` + `isInvalid`), focus on the first invalid field, 422/409 handled, submit disabled while pending, a dirty form asks before leaving (section 5)
- [ ] Amounts through `useFormat` (`formatAmountInput` / `parseAmountInput`); no `parseFloat` on a formatted string (section 5)
- [ ] Tables: `CardTable`, server paging and sorting with `keepPreviousData`, right-aligned formatted amounts, row actions in one menu with an `aria-label` that names the row, phone width: sideways scroll inside the card only (section 6)
- [ ] Void, post and delete confirm in a `Modal` that names the record and the consequence, shows the busy state and stays open on error (section 7)
- [ ] The focus ring is kept (no bare `outline-none`); icon-only buttons have a translated `aria-label`; a custom switch has `role="switch"` + `aria-checked`; a closed overlay that stays mounted is `inert`; no bare `grid-cols-N` (section 8)
