---
name: structured-logging
description: >-
  Arnfar logging and x-request-id contract for all services (Bun + Elysia, Next.js server, Rust). Read before writing or reviewing code that logs, reports errors or touches console.log, as in "add a console.log", "handle this error", "why can't I find this request in the logs", "clean up these logs".
metadata:
  version: "2.0.0"
---

# Structured Logging (Arnfar)

Every Arnfar service writes **one JSON object per line to stdout** in production and a pretty line in development. The container runtime collects stdout; no log files, transports or shipping code in the app.

The library is `createLogger` from `@arnfar-platform/shared` (`shared/src/lib/logger.ts`). Its keys are the contract: a line from one service and a line from another can then be joined on the same field and read as one story. **The schema below is the contract; deviating from it in one service breaks querying for all of them.**

> **Where the code is today.** Most backends still log with `console.log` text lines (the template's `presentation/plugins/logger.ts`). That is the state to move away from, not a pattern to copy. Change logging where the task touches it; do not rewrite a whole service's logging inside an unrelated task.

---

## The contract

The logger writes the first four keys itself. `request_id`, `actor_id` and the rest are fields you bind or pass.

| Field | Req | Type | Notes |
|---|:--:|---|---|
| `timestamp` | ✅ | ISO 8601 string | Written by the logger (`new Date().toISOString()`): UTC, milliseconds. |
| `level` | ✅ | lowercase string | `debug` `info` `warn` `error`. Written by the logger. |
| `module` | ✅ | string | The deploy unit: the repo folder name (`acc-arnfar-center`, `hr-module`). Set once in the service's `log.ts`, never per call. |
| `msg` | ✅ | string | **Static** lowercase phrase. See [Message discipline](#message-discipline). |
| `env` | ✅ | string | `local` `dev` `staging` `prod`, bound once in `log.ts` from `APP_ENV`. |
| `request_id` | ⬤ | string | Mandatory on every line inside a request. Absent only for startup, shutdown, consumers and cron (those carry `job_id` or `message_id`). |
| `actor_id` | ⬤ | string | Mandatory on a line written after authentication: the CIAM user id or the calling service's key id, as a string. |
| `tenant` fields | ⬤ | strings | `hof_id`, `com_id`, `branch_id` on every line about tenant data, as the repo names them. |
| `event` | ○ | dotted string | Machine-queryable name: `journal.post`, `payrun.approve`. |
| `err` | ○ | object | Only on `warn` / `error`. Fixed shape, see [Errors](#errors). |
| `duration_ms` | ○ | integer | Any operation that took measurable time. Integer, never a float or a string. |

Rules for every other field:

- **`snake_case`.** One query syntax across TypeScript and Rust.
- **IDs are strings, always.** Identity-provider ids exceed `Number.MAX_SAFE_INTEGER`. `"user_id": "289471029384710"`.
- **Suffix the unit**: `duration_ms`, `size_bytes`, `amount_lak` (whole kip), `amount_usd_minor`.
- **One level of nesting at most**, and only for `err`. Flatten the rest: `journal_id`, not `{ journal: { id } }`.

### Reserved names: never in a data object

`timestamp` `level` `module` `msg` `env` `request_id` `actor_id` `event` `err` `duration_ms`.

The shared logger spreads your data **after** its own keys (`{ level, module, msg, timestamp, ...bindings, ...data }`), so a data object with `level`, `msg`, `module` or `timestamp` silently overwrites the real value. Also avoid `message`, `error`, `time`, `requestId`, `traceId`, `correlationId`: they are other libraries' defaults and split one field into two.

---

## Levels

Choosing a level is choosing who gets woken up.

| Level | Test | Examples |
|---|---|---|
| `error` | A human must look at this. Something we own is broken. | Database unreachable, upstream 5xx, unhandled exception, an unbalanced journal refused by a trigger |
| `warn` | Degraded but handled. Watched in aggregate; nobody is paged. | Retry succeeded, a RabbitMQ message re-queued, a Vault read fell back to cache, a duplicate event ignored by idempotency |
| `info` | The audit trail of what the system did. | Request completed, document number issued, journal posted, pay run approved |
| `debug` | Developer-only detail. Off in production. | Parsed payload shape, intermediate computation |

**A user's mistake is not an `error`.** A rejected login, a failed validation, a 404, a 409: those are the request line at `info` or `warn`. Logging them at `error` trains everyone to ignore the error level.

The minimum level is `info` in production and `debug` elsewhere; `LOG_LEVEL` overrides it, so an incident can be debugged without a redeploy.

---

## Message discipline

`msg` is a **static string**. Variable parts go in fields.

```ts
✅ log.info("journal posted", { journal_id, line_count: 12, duration_ms: 41 })
❌ log.info(`posted journal ${journalId} with 12 lines in 41ms`)
```

The static form can be counted, alerted on and grouped; the interpolated form makes every line its own group.

Style: lowercase, no trailing punctuation, past tense for outcomes, five words or fewer.

**Log outcomes, not intentions.** One line per unit of work, after it finishes, with the result and the duration. A `started` line only for work that may never finish (a long job, a call that can hang).

**Event names.** When a line is something the business cares about, add `event` with a dotted `noun.verb` name. Keep the vocabulary small and reuse names; a new event name is a small API.

---

## Errors

Fixed shape, built by `errField(err)` (see the references), and **no stack traces in staging or production**:

```json
"err": { "type": "PostgresError", "message": "duplicate key value violates unique constraint", "code": "23505", "status": 409 }
```

`type` and `message` required; `code` and `status` when present.

**Never pass an `Error` object as a field.** `JSON.stringify(new Error("x"))` is `{}`: the shared logger would write `"err": {}`. Always `{ err: errField(err) }`.

A `warn` or `error` line answers what, where, to whom and during what on its own: the id of every entity involved (`<entity>_id`, strings), `actor_id`, the tenant ids, `event`, and `step` when the operation has more than one step.

An expected outcome (400, 401, 403, 404, 409, 422) is not logged by the code that raised it: the request line is its one record and carries `err`. Unexpected failures are logged once, at the request boundary (`onError`), and propagate untouched below it. **Never log and rethrow.**

---

## Request ID propagation

One id per inbound request, threaded through every service it touches. **Header: `x-request-id`. Every service, no exceptions.**

1. The outermost service (the Next.js server, or the backend for direct API calls) reuses an inbound `x-request-id` when it is a short token (`^[A-Za-z0-9._-]{1,128}$`), otherwise generates `crypto.randomUUID()`.
2. It echoes the id on the response, so support can read it off a failed request.
3. Every outbound call forwards it: service-to-service calls with `x-api-key`, the shared Drive and Notification clients, the CIAM proxy. Put it in the one HTTP helper, never at call sites.
4. Events carry it too: publish with `{ correlationId: <request id> }` (the shared envelope's `correlationId`, or an `x-request-id` message header with a raw amqplib publisher), and a consumer binds it as `request_id` on its child logger for that message (`backend-events`).
5. Bind it to a **child logger** once per request (`log.child({ request_id })`); never pass it by hand to each call.

Wiring: `references/elysia.md` (backends) and `references/nextjs.md` (Next.js server code).

---

## Redaction and PII

The shared logger has **no redaction**. Safety comes from what you pass, so a reviewer checks every data object in the diff.

- **Never pass** a request or response body, a headers object, a whole entity row, a session, a token, an API key, a Vault value, or a connection string. Pass the two or three fields that matter, or the shape (`body_size_bytes`, `field_count`).
- **URLs with credentials** (`amqp://`, `postgres://`) go through `redactUrlCredentials` (`backend/src/lib/log-sanitizer.ts` in template-based repos) before they reach a log line or an error message.
- Arnfar handles accounting, payroll, tax and identity data. **Never log** national id or passport numbers, full bank account numbers, salaries of a named person, full phone numbers, tax ids of individuals, or document contents. Log a reference instead: `employee_id` not the name, `account_last4` not the account number.
- **Lao text is fine** and must not be escaped: `"department": "ກົມການເງິນ"` is correct; `ກ...` means something double-encoded it.

---

## Noise control

- **Skip health checks and static assets**: `/health`, `/_next/static`, `/favicon.ico`.
- **Never log inside a loop.** Aggregate and log once: `{ processed: 480, failed: 3 }`.
- **`path` on the request line is the route pattern** (Elysia `route`: `/api/journals/:id`), never the resolved URL. An unmatched route logs `-`. A customer link whose path holds a secret code is never written, even as a pattern parameter value.
- **Sample** a success path above about 50 requests per second; log every failure.

---

## Rust services

Services on `tracing` + `tracing-subscriber` use the JSON formatter and mirror the names: `timestamp`, `level` (lowercase), `module` (the repo folder), `msg` (the message field renamed), `request_id`, `actor_id`, `err` with the same shape. The rules above apply unchanged.

---

## Verification checklist

- [ ] Logs through the service's `log.ts` (`createLogger` from `@arnfar-platform/shared`, or the Next.js mirror); no new `console.log` / `console.error` in the diff; no log file, transport or shipping code (The contract)
- [ ] `module` and `env` bound once; `NODE_ENV=production` in deployed images, so lines are JSON (The contract)
- [ ] `request_id` on every in-request line, echoed on the response, forwarded on every outbound call and event; bound once on a child logger and sent from the one HTTP helper, never passed by hand; a job or consumer line carries `job_id` or `message_id` (Request ID propagation)
- [ ] `actor_id` and tenant ids on every line written after authentication (The contract)
- [ ] `msg` static, no interpolation; fields `snake_case`; ids as strings; units suffixed (`duration_ms` an integer); no nesting except `err`; no reserved key in a data object, and no `message`, `error`, `requestId` or `correlationId` key (The contract, Message discipline)
- [ ] One line per unit of work, after it finishes; none inside a loop; no `started` line for work that always ends (Message discipline, Noise control)
- [ ] A user's mistake (validation, 401, 404, 409) is never logged at `error` (Levels)
- [ ] `err` built with `errField`, never a raw `Error`; no stack outside `local` / `dev`; a `warn` or `error` line carries the ids of the entities involved (Errors)
- [ ] Expected 4xx not logged by the code that raised it; unexpected errors logged once, at the request boundary; no log and rethrow (Errors)
- [ ] No body, header, token, key, Vault value or credentialed URL in any data object; grep the output for `token`, `password`, `x-api-key` (Redaction and PII)
- [ ] No whole entity row or session, and no national id, passport, bank account number, salary, phone number, tax id or document content: log a reference such as `employee_id` or `account_last4` (Redaction and PII)
- [ ] `path` is the route pattern; health checks skipped (Noise control)
- [ ] Lao text renders as Lao (Redaction and PII)
- [ ] No OpenTelemetry SDK, span or meter added (Deliberately out of scope)

---

## Deliberately out of scope

Distributed tracing (OpenTelemetry) and application metrics are not part of this contract, by decision. Do not add an OTel SDK, spans or a meter provider on the grounds of "observability best practice": `request_id` across services answers most questions at a fraction of the cost. When a concrete question appears that `request_id` cannot answer (which hop is intermittently slow), say so and let the owner decide. If the owner asks for tracing, help, but say once that the contract omits it.

---

## References

Read the one matching the code being written:

- `references/elysia.md`: `log.ts`, `errField`, the request plugin (request id, child logger, request line, `onError`), auth binding of `actor_id`, outbound calls, RabbitMQ consumers.
- `references/nextjs.md`: the server-side mirror of the logger, `x-request-id` in `proxy.ts`, route handlers and server actions, forwarding to the backend, client code.
