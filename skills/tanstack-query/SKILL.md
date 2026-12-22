---
name: tanstack-query
description: >-
  TanStack Query v5 over apiClient in Arnfar web and Expo frontends. Use when writing an API module (<x>.api.ts), a hook that calls the backend, a query key, a mutation, invalidation or optimistic update, 401 or logout handling, or on "load this list", "save this form", "the data doesn't refresh".
---

# Data with TanStack Query (Arnfar)

Read `frontend-standard` first. Match the repo's existing hooks (`acc-arnfar-center`: `features/sales/hooks/use-sales-quotations.ts` is the reference).

## 1. API module

One plain object per resource over `apiClient`, typed with the backend's DTOs (`backend-request-response`):

```ts
import { apiClient } from "@/core/http/apiClient";
import { API_PREFIX } from "@/core/config";

const BASE = `${API_PREFIX}/expense-claims`;

export type ExpenseClaimStatus = "draft" | "submitted" | "approved" | "rejected";

export type ExpenseClaim = {
  id: string;
  claimNo: string;
  employeeName: string;
  amountLak: number;
  status: ExpenseClaimStatus;
  claimDate: string;
  rowVersion: number;
};

export type ExpenseClaimPage = { items: ExpenseClaim[]; total: number };

export type ExpenseClaimListParams = {
  status?: ExpenseClaimStatus;
  search?: string;
  limit: number;
  offset: number;
};

export type SaveExpenseClaimInput = {
  employeeId: string;
  amountLak: number;
  claimDate: string;
  description?: string;
};

type OrgHeaders = Record<string, string>;

function listQuery(p: ExpenseClaimListParams): string {
  const q = new URLSearchParams({ limit: String(p.limit), offset: String(p.offset) });
  if (p.status) q.set("status", p.status);
  if (p.search) q.set("search", p.search);
  return q.toString();
}

export const expenseClaimsApi = {
  list: (headers: OrgHeaders, p: ExpenseClaimListParams) =>
    apiClient.get<ExpenseClaimPage>(`${BASE}?${listQuery(p)}`, headers),
  detail: (headers: OrgHeaders, id: string) =>
    apiClient.get<ExpenseClaim>(`${BASE}/${id}`, headers),
  create: (headers: OrgHeaders, input: SaveExpenseClaimInput) =>
    apiClient.post<ExpenseClaim>(BASE, input, headers),
  update: (headers: OrgHeaders, id: string, input: SaveExpenseClaimInput & { rowVersion: number }) =>
    apiClient.put<ExpenseClaim>(`${BASE}/${id}`, input, headers),
  submit: (headers: OrgHeaders, id: string) =>
    apiClient.post<ExpenseClaim>(`${BASE}/${id}/submit`, {}, headers),
};
```

- Check the exact `apiClient` method signatures in the repo (`core/http/apiClient.ts`) before copying: argument order differs between repos.
- Money from the backend: LAK as a whole-number `number` (or a string for `bigint` columns, converted where shown); other currencies as decimal strings. Never compute money with floats beyond display.
- The repo's paged helper (`shared/api/paged-list.ts` in `acc-arnfar-center`) when it exists, instead of a hand-written query string.

## 2. Query keys

Add a family to `core/query/queryKeys.ts`:

```ts
expenseClaims: {
  all: () => ["expenseClaims"] as const,
  list: (p: ExpenseClaimListParams) => ["expenseClaims", "list", p] as const,
  detail: (id: string) => ["expenseClaims", "detail", id] as const,
},
```

Every key of the family starts with the same first element, so `invalidateQueries({ queryKey: queryKeys.expenseClaims.all() })` refreshes all of it.

## 3. Reads

```ts
"use client";

import { keepPreviousData, useQuery } from "@tanstack/react-query";
import { queryKeys } from "@/core/query/queryKeys";
import { useOrgHeaders } from "@/core/hooks/use-org-headers";
import { expenseClaimsApi, type ExpenseClaimListParams } from "../api/expense-claims.api";

export function useExpenseClaims(params: ExpenseClaimListParams) {
  const headers = useOrgHeaders();
  return useQuery({
    queryKey: [...queryKeys.expenseClaims.list(params), headers?.["x-branch-id"]],
    queryFn: () => expenseClaimsApi.list(headers!, params),
    enabled: !!headers,
    placeholderData: keepPreviousData,
    staleTime: 30_000,
  });
}
```

- **Tenant data always**: `enabled: !!headers` (no request with an empty tenant during a branch switch) and the branch id in the key (no other branch's rows from cache).
- Lists: `keepPreviousData` so paging does not flash a skeleton; `isPending` → skeleton, `isError` → `ErrorState` with `refetch`, empty `items` → `EmptyState`.
- Polling (`refetchInterval`) only where the screen is a live queue and the contract allows the load.
- Never copy server data into `useState` to edit it; a form gets its initial values from the query once (keyed by `id` and `rowVersion`).

## 4. Writes

```ts
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { useTranslations } from "next-intl";
import { toast } from "sonner";
import { ApiError } from "@/core/http/apiClient";

function errorKey(err: unknown): string {
  if (err instanceof ApiError) {
    const code = (err.body.error as { code?: string } | undefined)?.code;
    switch (code) {
      case "CONFLICT": return "changedByOther";
      case "EXPENSE_CLAIM_NOT_EDITABLE": return "notEditable";
    }
    if (err.status === 402) return "planLimit";
  }
  return "saveFailed";
}

export function useCreateExpenseClaim() {
  const qc = useQueryClient();
  const headers = useOrgHeaders();
  const t = useTranslations("expenseClaims.toasts");
  return useMutation({
    mutationFn: (input: SaveExpenseClaimInput) => expenseClaimsApi.create(headers!, input),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: queryKeys.expenseClaims.all() });
      toast.success(t("saved"));
    },
    onError: (err: unknown) => toast.error(t(errorKey(err))),
  });
}
```

- Invalidate the family (and any other family the write changes, such as a balance); do not patch the cache by hand unless the screen needs an optimistic update.
- Map the backend's error `code` (`{ error: { code, message, statusCode } }`) to a translated key; never toast `err.message` or the raw body.
- 409 on a stale `rowVersion`: tell the user the record changed and reload it; never retry the write automatically.
- 422 field errors: show them on the fields (`frontend-ui` §5).
- Disable the submit button while `isPending`; one submit per click.
- Optimistic updates only for reversible toggles, with `onMutate` snapshot, `onError` rollback and `onSettled` invalidate.

## 5. Session and cache

- `apiClient` handles 401 → refresh → retry once; a failed refresh ends the session (`AuthProvider` redirects). Do not add your own retry for 401.
- `QueryClient` defaults live in `app/providers.tsx` (or `core/query/query-client-options.ts`); do not create another `QueryClient`.
- `acc-arnfar-center` persists the cache to `sessionStorage`: on logout or account switch clear it as the repo does before the hard navigation, so the next user never sees cached rows.

## 6. Tests

Test the pure parts with `bun:test`: query-string builders, error-code → key mapping, mappers from DTO to view. Hooks themselves are covered by the screen check in the browser.

## 7. Checklist

- [ ] API module: one object per resource over `apiClient`, typed with the contract's DTOs; no `fetch` elsewhere; no money computed with floats (section 1)
- [ ] Key family in `core/query/queryKeys.ts` with `all()`; branch in tenant keys; `enabled: !!headers` (sections 2, 3)
- [ ] Lists use `keepPreviousData` and draw the pending, error (with `refetch`) and empty states; no `refetchInterval` unless the screen is a live queue; server data is not copied into `useState` (section 3)
- [ ] Mutations invalidate the family, and any other family the write changes; no cache patched by hand; an optimistic update only for a reversible toggle, with snapshot, rollback and `onSettled` invalidate (section 4)
- [ ] Errors mapped to translated keys by `code`; `err.message` or the raw body is never shown (section 4)
- [ ] 409, 402 and 422 handled as the contract's Errors line says: a 409 reloads the record and never retries the write, a 422 shows on the fields; submit disabled while `isPending` (section 4)
- [ ] No second `QueryClient`; no own retry for a 401; the persisted cache is cleared on logout or account switch (section 5)
- [ ] Query-string builders, the error-code mapping and mappers have a `bun:test` (section 6)
