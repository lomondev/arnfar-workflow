# Next.js server code

Next.js frontends in the platform are thin: most calls go from the browser to the backend (`apiClient` and the `rewrites` in `next.config.ts`), so the backend is the outermost service that assigns `x-request-id`. Next.js server code logs only what it does itself: route handlers under `app/api/`, server components that call `BACKEND_URL`, and server actions where an older repo has them (`nextjs-standard`: no new ones).

## Contents

- [log.ts: the server-side logger](#logts-the-server-side-logger)
- [Getting the request id](#getting-the-request-id)
- [Route handlers that proxy to the backend](#route-handlers-that-proxy-to-the-backend)
- [Server actions](#server-actions)
- [Client code](#client-code)
- [Gotchas](#gotchas)

---

## log.ts: the server-side logger

`frontend/src/lib/log.ts`. Import it only from server code (route handlers, server actions, server components, `instrumentation.ts`), never from a `"use client"` file.

When the frontend already depends on `@arnfar-platform/shared`, use its logger and skip the mirror:

```ts
import { createLogger, type Logger } from "@arnfar-platform/shared/lib";

const env: string = process.env.APP_ENV ?? (process.env.NODE_ENV === "production" ? "prod" : "local");

/** module = the repo folder name plus `-frontend`. */
export const log: Logger = createLogger("drive-module-frontend").child({ env });
```

Otherwise add this mirror. It writes the same keys as the shared logger, so lines from both join on the same fields. Do not add a GitHub Packages dependency to a frontend only for logging.

```ts
type LogLevel = "debug" | "info" | "warn" | "error";

export interface Logger {
  debug(msg: string, data?: Record<string, unknown>): void;
  info(msg: string, data?: Record<string, unknown>): void;
  warn(msg: string, data?: Record<string, unknown>): void;
  error(msg: string, data?: Record<string, unknown>): void;
  child(bindings: Record<string, unknown>): Logger;
}

const LEVELS: Record<LogLevel, number> = { debug: 0, info: 1, warn: 2, error: 3 };
const isProd: boolean = process.env.NODE_ENV === "production";
const minLevel: number = LEVELS[(process.env.LOG_LEVEL as LogLevel | undefined) ?? (isProd ? "info" : "debug")];
const env: string = process.env.APP_ENV ?? (isProd ? "prod" : "local");

/** The deploy unit: the repo folder name. */
const SERVICE = "acc-arnfar-center-frontend";

function make(bindings: Record<string, unknown>): Logger {
  const write = (level: LogLevel, msg: string, data?: Record<string, unknown>): void => {
    if (LEVELS[level] < minLevel) return;
    const entry: Record<string, unknown> = {
      level,
      module: SERVICE,
      msg,
      timestamp: new Date().toISOString(),
      ...bindings,
      ...data,
    };
    const out = level === "error" ? console.error : level === "warn" ? console.warn : console.log;
    out(isProd ? JSON.stringify(entry) : `[${level.toUpperCase()}] [${SERVICE}] ${msg} ${JSON.stringify({ ...bindings, ...data })}`);
  };
  return {
    debug: (msg, data) => write("debug", msg, data),
    info: (msg, data) => write("info", msg, data),
    warn: (msg, data) => write("warn", msg, data),
    error: (msg, data) => write("error", msg, data),
    child: (more) => make({ ...bindings, ...more }),
  };
}

export const log: Logger = make({ env });

export type ErrField = { type: string; message: string; code?: string | number; status?: number; stack?: string };

/** The only way an error enters a log line. A raw Error serialises to `{}`. */
export function errField(err: unknown): ErrField {
  const hideLogin = (s: string): string => s.replace(/([a-z][a-z0-9+.-]*:\/\/)\S*@/gi, "$1[credentials]@");
  if (!(err instanceof Error)) return { type: typeof err, message: hideLogin(String(err)) };
  const e = err as Error & { code?: unknown; status?: unknown };
  const field: ErrField = { type: e.name, message: hideLogin(e.message) };
  if (typeof e.code === "string" || typeof e.code === "number") field.code = e.code;
  if (typeof e.status === "number") field.status = e.status;
  if (!isProd && e.stack) field.stack = e.stack;
  return field;
}
```

Use `-frontend` after the repo folder name for `module`, so a frontend line and a backend line of the same repo stay apart.

## Getting the request id

`frontend/src/lib/request-id.ts`:

```ts
import { headers } from "next/headers";

const SAFE_ID = /^[A-Za-z0-9._-]{1,128}$/;

/** Reuse the caller's id when it is a short token; otherwise start a new one for this server call. */
export async function getRequestId(): Promise<string> {
  const inbound = (await headers()).get("x-request-id");
  return inbound && SAFE_ID.test(inbound) ? inbound : crypto.randomUUID();
}
```

Call it once per server call and pass the value down. `proxy.ts` (next-intl locale routing) stays as it is: its matcher skips `/api`, and it cannot hand a new header to server code without overriding the request headers.

## Route handlers that proxy to the backend

Forward the id, echo it, and log only what the handler itself decides (a fallback, an upstream failure).

```ts
import { NextRequest, NextResponse } from "next/server";
import { errField, log } from "@/lib/log";

const BACKEND_URL: string = process.env.BACKEND_URL || "http://localhost:4020";
const SAFE_ID = /^[A-Za-z0-9._-]{1,128}$/;

type Params = { userId: string };

export async function GET(req: NextRequest, { params }: { params: Promise<Params> }): Promise<NextResponse> {
  const { userId } = await params;
  const inbound = req.headers.get("x-request-id");
  const requestId = inbound && SAFE_ID.test(inbound) ? inbound : crypto.randomUUID();
  const reqLog = log.child({ request_id: requestId, path: "/api/template/user-permissions/[userId]" });
  const startedAt = performance.now();
  try {
    const res = await fetch(`${BACKEND_URL}/api/template/user-permissions/${encodeURIComponent(userId)}`, {
      headers: { "Content-Type": "application/json", "x-request-id": requestId },
    });
    if (!res.ok) {
      reqLog.warn("permissions fallback used", {
        event: "permissions.fetch",
        user_id: userId,
        status: res.status,
        duration_ms: Math.round(performance.now() - startedAt),
      });
      return NextResponse.json({ userId, permissions: [] }, { status: 200, headers: { "x-request-id": requestId } });
    }
    const data: unknown = await res.json();
    return NextResponse.json(data, { status: 200, headers: { "x-request-id": requestId } });
  } catch (err) {
    reqLog.error("backend unreachable", {
      event: "permissions.fetch",
      user_id: userId,
      err: errField(err),
      duration_ms: Math.round(performance.now() - startedAt),
    });
    return NextResponse.json({ userId, permissions: [] }, { status: 200, headers: { "x-request-id": requestId } });
  }
}
```

A silent `catch {}` that hides a backend failure, as in the template's handlers today, is the case to fix when a task touches one: the fallback stays, the line explains it.

## Server actions

```ts
"use server";

import { errField, log } from "@/lib/log";
import { getRequestId } from "@/lib/request-id";

const BACKEND_URL: string = process.env.BACKEND_URL || "http://localhost:4020";

export async function approveDocument(documentId: string): Promise<{ ok: boolean; requestId: string }> {
  const requestId = await getRequestId();
  const actionLog = log.child({ request_id: requestId, event: "document.approve", document_id: documentId });
  try {
    const res = await fetch(`${BACKEND_URL}/api/documents/${encodeURIComponent(documentId)}/approve`, {
      method: "POST",
      headers: { "x-request-id": requestId },
    });
    return { ok: res.ok, requestId };
  } catch (err) {
    actionLog.error("backend unreachable", { err: errField(err) });
    return { ok: false, requestId };
  }
}
```

The backend logs the outcome on its request line; the action logs only its own failure. Return the request id so the UI can show it.

## Client code

- No `console.log` in shipped client code. Remove debugging lines before review.
- Keep the backend's `x-request-id` on errors so support can find the request: in `apiClient`, read `res.headers.get("x-request-id")` when building `ApiError`, and show it in the error state as a short reference (an i18n key, Lao and English).
- Client errors are not shipped to a log store from the browser; an error boundary shows a safe message with that reference.

## Gotchas

- `headers()` is async in Next.js 15 and 16: `await` it.
- A module-level `log` import in a file that becomes a client component pulls `process.env` reads into the bundle: keep `log.ts` imports in server files only.
- `module` is a literal in `log.ts`; do not read it from `SERVICE_ID` or `SERVICE_CODE`, which name the CIAM registration, not the deploy unit.
