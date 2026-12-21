# Bun + Elysia backends

The wiring for a template-based backend (`backend/src/...`, Elysia 1.4, `@arnfar-platform/shared` ≥ 1.11). Adjust paths to the repo's layout; keep the names.

## Contents

- [log.ts: the one logger](#logts-the-one-logger)
- [errField](#errfield)
- [The request plugin](#the-request-plugin)
- [Binding the actor after auth](#binding-the-actor-after-auth)
- [Using it in routes and use cases](#using-it-in-routes-and-use-cases)
- [Outbound calls](#outbound-calls)
- [RabbitMQ consumers and jobs](#rabbitmq-consumers-and-jobs)
- [Tests](#tests)
- [Gotchas](#gotchas)

---

## log.ts: the one logger

`backend/src/lib/log.ts`. Nothing else in the service calls `createLogger`.

```ts
import { createLogger, type Logger } from "@arnfar-platform/shared";
import { redactUrlCredentials } from "./log-sanitizer";

/** The deploy unit: the repo folder name. */
const SERVICE = "acc-arnfar-center";

const env: string = process.env.APP_ENV ?? (process.env.NODE_ENV === "production" ? "prod" : "local");
const keepStack: boolean = env === "local" || env === "dev";

export const log: Logger = createLogger(SERVICE).child({ env });

export type ErrField = {
  type: string;
  message: string;
  code?: string | number;
  status?: number;
  stack?: string;
};

/** The only way an error enters a log line. A raw Error serialises to `{}`. */
export function errField(err: unknown): ErrField {
  if (!(err instanceof Error)) {
    return { type: typeof err, message: redactUrlCredentials(String(err)) };
  }
  const e = err as Error & { code?: unknown; status?: unknown };
  // drizzle-orm's DrizzleQueryError is "Failed query: <sql>\nparams: <every bound value>", in `message` and so in `stack`.
  const message = e.message.split("\nparams: ")[0] ?? "";
  const field: ErrField = { type: e.name, message: redactUrlCredentials(message) };
  // Drizzle wraps the driver error: the SQLSTATE is on `cause`.
  const code = e.code ?? (e.cause as { code?: unknown } | undefined)?.code;
  if (typeof code === "string" || typeof code === "number") field.code = code;
  if (typeof e.status === "number") field.status = e.status;
  if (keepStack && e.stack) {
    const stack = e.stack.includes(e.message) ? e.stack.replace(e.message, () => message) : `${e.name}: ${message}`;
    field.stack = redactUrlCredentials(stack);
  }
  return field;
}

export type { Logger };
```

`log-sanitizer.ts` already exists in template-based repos. In a repo without it, copy `redactUrlCredentials` from the template rather than writing a second version.

## errField

- `type` is the class name (`PostgresError`, `ValidationError`, `NotFoundError`), `message` the text with URL logins hidden.
- The `params:` part of a Drizzle error is cut: it holds passwords, tokens and personal values. Test that a failing query logs none of them.
- `code` comes through for Postgres errors (`23505`, `23503`, `40001`, custom trigger codes such as `AP002`) and for the repo's typed errors that carry one.
- `status` comes from the repo's typed HTTP errors.
- Stacks only in `local` / `dev`.

## The request plugin

`backend/src/presentation/plugins/logger.ts`, replacing the `console.log` version. It is registered where `requestLogger` is today (after `errorHandler`, before the routes).

A request's context lives in a `WeakMap` keyed by the `Request`, filled in `onRequest`. That makes it available in every later hook, including `onError` and a 404 where no route matched and `derive` never ran.

```ts
import { Elysia, StatusMap } from "elysia";
import { errField, log as baseLog, type ErrField, type Logger } from "../../lib/log";

type RequestCtx = {
  requestId: string;
  startedAt: number;
  log: Logger;
  actorId?: string;
  err?: ErrField;
};

const ctxByRequest = new WeakMap<Request, RequestCtx>();
const SAFE_ID = /^[A-Za-z0-9._-]{1,128}$/;
const SKIP_PATHS = new Set<string>(["/health", "/api/health", "/favicon.ico"]);

/** The request's child logger, or the base logger outside a request. */
export function requestLog(request: Request): Logger {
  return ctxByRequest.get(request)?.log ?? baseLog;
}

/** Called once auth knows who is calling; later lines and the request line carry actor_id. */
export function bindActor(request: Request, actorId: string): Logger {
  const ctx = ctxByRequest.get(request);
  if (!ctx) return baseLog.child({ actor_id: actorId });
  if (ctx.actorId !== actorId) {
    ctx.actorId = actorId;
    ctx.log = ctx.log.child({ actor_id: actorId });
  }
  return ctx.log;
}

/** The request id to forward on outbound calls and events. */
export function requestIdOf(request: Request): string | undefined {
  return ctxByRequest.get(request)?.requestId;
}

function statusCode(status: unknown): number {
  if (typeof status === "number") return status;
  if (typeof status === "string" && status in StatusMap) {
    return StatusMap[status as keyof typeof StatusMap];
  }
  return 200;
}

export const requestLogger = new Elysia({ name: "request-logger" })
  .onRequest(({ request, set }) => {
    const inbound = request.headers.get("x-request-id");
    const requestId = inbound && SAFE_ID.test(inbound) ? inbound : crypto.randomUUID();
    set.headers["x-request-id"] = requestId;
    ctxByRequest.set(request, {
      requestId,
      startedAt: performance.now(),
      log: baseLog.child({ request_id: requestId }),
    });
  })
  .derive({ as: "global" }, ({ request }) => ({
    requestId: ctxByRequest.get(request)?.requestId ?? "-",
    log: requestLog(request),
  }))
  .onError({ as: "global" }, ({ request, error, code, set }) => {
    const ctx = ctxByRequest.get(request);
    const field = errField(error);
    if (ctx) ctx.err = field;
    // Elysia's own codes are expected outcomes; a typed error carries its status; anything else is a 500.
    const status: number =
      code === "NOT_FOUND" ? 404
      : code === "VALIDATION" ? 422
      : code === "PARSE" ? 400
      : field.status ?? (statusCode(set.status) >= 400 ? statusCode(set.status) : 500);
    // Expected outcomes are recorded once, on the request line. Only the unexpected is logged here.
    if (status >= 500) {
      requestLog(request).error("request failed", { err: field });
    }
  })
  .onAfterResponse({ as: "global" }, ({ request, route, set }) => {
    const ctx = ctxByRequest.get(request);
    const path = route || "-";
    if (!ctx || SKIP_PATHS.has(path)) return;
    const status = statusCode(set.status);
    const data: Record<string, unknown> = {
      event: "http.request",
      method: request.method,
      path,
      status,
      duration_ms: Math.round(performance.now() - ctx.startedAt),
    };
    if (ctx.err && status < 500) data.err = ctx.err;
    if (status >= 500) ctx.log.error("request completed", data);
    else if (status >= 400) ctx.log.warn("request completed", data);
    else ctx.log.info("request completed", data);
  });
```

Notes:
- Inside `onError`, an error with no `status` of its own and no 4xx already set is unexpected (500). Match the status mapping to the repo's `errorHandler` plugin when it differs.
- `route` is the matched pattern (`/api/journals/:id`). It never contains the customer-link code that `secretPath.ts` guards in `acc-arnfar-center`; if a repo puts a secret in a static path segment, log `-` for that route.
- The request line is the record of every expected 4xx: do not log those again in a use case.

## Binding the actor after auth

Mount this after the identity guard: `serviceAuth` (`ciamGuard` from `@arnfar-platform/ciam-client`) in apps, `requireApiKey(...)` on internal routes of a module. It overrides `log` with the actor-bound child for the handlers below it.

```ts
import { Elysia } from "elysia";
import { bindActor, requestLog } from "./logger";

export const actorLogger = new Elysia({ name: "actor-logger" }).derive(
  { as: "scoped" },
  (ctx) => {
    const c = ctx as typeof ctx & { user?: { userId: string }; serviceId?: string };
    // ciamGuard gives userId "" on public paths: treat it as no actor.
    const actorId: string | undefined = c.user?.userId || (c.serviceId ? `service:${c.serviceId}` : undefined);
    return { log: actorId ? bindActor(ctx.request, actorId) : requestLog(ctx.request) };
  },
);
```

Tenant ids (`hof_id`, `com_id`, `branch_id`) are bound the same way where the route resolves them: `log.child({ hof_id, com_id, branch_id })`, passed down.

## Using it in routes and use cases

Routes get `log` from the context. Use cases receive a `Logger` as a parameter (or in their dependencies object); they never import the base `log` for in-request work, or the line loses `request_id`.

```ts
import { Elysia, t } from "elysia";
import { actorLogger } from "../plugins/actorLogger";
import { postJournal } from "../../application/usecases/postJournal";

export const journalRoutes = new Elysia({ prefix: "/api/journals" })
  .use(actorLogger)
  .post(
    "/:id/post",
    async ({ params, log }) => {
      const result = await postJournal({ journalId: params.id }, { log });
      return result;
    },
    { params: t.Object({ id: t.String() }) },
  );
```

```ts
import type { Logger } from "../../lib/log";

type Deps = { log: Logger };

export async function postJournal(input: { journalId: string }, deps: Deps): Promise<{ posted: true }> {
  const startedAt = performance.now();
  // ... validate balance, insert lines in one transaction ...
  deps.log.info("journal posted", {
    event: "journal.post",
    journal_id: input.journalId,
    line_count: 12,
    duration_ms: Math.round(performance.now() - startedAt),
  });
  return { posted: true };
}
```

A use case that throws a typed error does not log it. The request plugin records it.

## Outbound calls

Every service-to-service call forwards the id. Put it in the repo's one HTTP helper:

```ts
import { requestIdOf } from "../presentation/plugins/logger";

export async function callService(
  request: Request,
  url: string,
  init: RequestInit & { apiKey: string },
): Promise<Response> {
  const headers = new Headers(init.headers);
  headers.set("x-api-key", init.apiKey);
  const requestId = requestIdOf(request);
  if (requestId) headers.set("x-request-id", requestId);
  return fetch(url, { ...init, headers });
}
```

A proxy route (CIAM, Organization, Subscription) forwards the inbound `x-request-id` and passes the upstream's echo back unchanged; `ciamProxy.test.ts` in `acc-arnfar-center` already asserts that.

## RabbitMQ consumers and jobs

Outside a request there is no `request_id` to invent. Publish with the request id in the message headers; the consumer binds it:

```ts
import type { ConsumeMessage } from "amqplib";
import { errField, log } from "../../lib/log";

export async function handlePayrunApproved(msg: ConsumeMessage): Promise<void> {
  // Raw amqplib publishers put the id in a header; the shared envelope carries it as `correlationId`.
  const headers = msg.properties.headers ?? {};
  const requestId = typeof headers["x-request-id"] === "string" ? headers["x-request-id"] : undefined;
  const msgLog = log.child({
    event: "payrun.approved.consume",
    message_id: String(msg.properties.messageId ?? "-"),
    ...(requestId ? { request_id: requestId } : {}),
  });
  const startedAt = performance.now();
  try {
    // ... idempotent handling keyed on a stable source id ...
    msgLog.info("message handled", { duration_ms: Math.round(performance.now() - startedAt) });
  } catch (err) {
    msgLog.error("message failed", { err: errField(err), duration_ms: Math.round(performance.now() - startedAt) });
    throw err;
  }
}
```

The consumer boundary is the one place that logs and rethrows: the rethrow goes to the channel's nack and retry logic, which does not log.

Cron and startup lines carry `job_id` or nothing beyond the base fields. Replace the boxed startup table in `index.ts` with one `log.info("service started", { port, dependencies_ok: 5, dependencies_failed: 0 })` line in production; the table may stay behind `env === "local"`.

## Tests

- Unit tests do not assert on log output unless the task is about logging.
- A logging task tests `errField` (Error, non-Error, a Postgres-style error with `code`, a URL with credentials in the message) and one request through the plugin, capturing `console.log` / `console.warn` / `console.error` with `spyOn` from `bun:test` and parsing the JSON line with `NODE_ENV=production`.

## Gotchas

- **`NODE_ENV` decides the format** in the shared logger, and `minLevel` is read once at import. Set env vars before the first import in tests.
- **Data overwrites reserved keys**: `log.info("x", { level: "high" })` writes `"level": "high"`. Rename domain fields (`risk_level`).
- **`console.error(err)` in a catch** is the habit to remove: it prints a stack and none of the contract fields.
- **`set.status` can be a string** (`"Not Found"`): `statusCode()` maps it through `StatusMap`.
- **A `derive` value is undefined in `onError`** when the error happened before transform (a parse error, a 404). That is why the context lives in the `WeakMap`.
