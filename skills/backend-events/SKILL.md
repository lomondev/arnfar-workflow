---
name: backend-events
description: >-
  RabbitMQ events between Arnfar services with @arnfar-platform/shared (EventPublisher, EventConsumer) or the repo's own amqplib publisher: topic exchanges arnfar.<domain>, routing key = event name (noun.verb, dotted), the envelope { id, event, timestamp, source, correlationId, data, version }, publishing after the transaction commits, idempotent consumers keyed on a stable source id, retries and the arnfar.dlx dead-letter queue, a catch-up path for lost messages, and versioning a payload other repos consume. Use it whenever you publish or consume an event, add a queue or binding, handle a duplicate or out-of-order message, or change an event payload, even when the user only says "notify the other service", "sync this from Organization" or "post this to Accounting".
---

# Events (RabbitMQ)

An event that another repo consumes is a **contract** (platform SDLC: look it up in `docs/platform/contracts.md`, plan both sides, provider first, add rather than change). Open the repo's existing publisher and one consumer before writing a new one; repos differ:

| Repo | Publisher | Consumer |
|---|---|---|
| template-based apps | `infrastructure/events/publisher.ts` (`initPublisher()`, `publish(exchange, routingKey, data)`; null when `RABBITMQ_URL` is unset) | `infrastructure/events/subscriber.ts` (raw amqplib, ack or `nack(msg, false, false)`) |
| `acc-arnfar-center` | `getPublisher()?.publish(...)` after the write | own consumers (for example `orgMirrorConsumer.ts`) plus a catch-up worker |
| `ciam-authentication` | `events/broker-publisher.ts` (reconnecting, on the shared `EventPublisher`) | shared `EventConsumer` |
| library | `@arnfar-platform/shared` `createPublisher(service)` / `createConsumer(service)` | `subscribe(exchange, routingKey, handler, { queueName, maxRetries, retryDelay })` |

Use what the repo has. Do not add a second publisher to a repo.

## 1. Names and envelope

- Exchange: `arnfar.<domain>` (`arnfar.auth`, `arnfar.organization`, `arnfar.subscription`, `arnfar.accounting`), type `topic`, durable.
- Routing key = event name: lowercase, dotted, `noun.past_verb` (`head_office.updated`, `pay_run.approved`, `asset.depreciation_posted`).
- Queue: `<service>.<exchange>.<routingKey>` (the shared consumer's default), durable, dead-lettered to `arnfar.dlx` → `<queue>.dlq`.
- Envelope (shared `EventEnvelope`): `id` (uuid per message), `event`, `timestamp`, `source` (the publishing service), `correlationId`, `data`, `version`. Publish with `{ correlationId: <the request's x-request-id> }` so the consumer's log lines join the request (`structured-logging`).
- `data` carries ids and the facts a consumer needs to act **without calling back** in the common case; no secrets, no personal data beyond what the consumer must store, money as whole-kip integers or decimal strings with a currency.

## 2. Publish after commit

```ts
const result = await this.payRuns.withTransaction(async (repo) => {
  const run = await repo.findForUpdate(tenant, payRunId);
  if (!run) throw new NotFoundError("Pay run", payRunId);
  const approved = run.approve(actorId, this.clock.now());
  await repo.update(approved, run.rowVersion);
  return approved;
});

await this.events.publish("arnfar.payroll", "pay_run.approved", {
  payRunId: result.id,
  hofId: tenant.hofId,
  comId: tenant.comId,
  branchId: tenant.branchId,
  periodEnd: result.periodEnd,
  totalNetLak: result.totalNetLak.toString(),
}, { correlationId: requestId });
```

- **Never publish inside the transaction**: a rollback after a publish leaves consumers acting on data that does not exist.
- The use case depends on an `EventPort` interface (`publish(exchange, key, data, options)`), not on amqplib, so tests use a fake.
- A publish failure after commit must not fail the request the user already succeeded with. Log it (`warn`, `event`, ids) and rely on the recovery path below.

### When a lost message is not acceptable

Fire-and-forget loses a message when the broker is down at the wrong moment. For events that move money or ledger state (anything reaching the Accounting Entries Engine, payments), the plan must name one recovery path:
- **Outbox**: write the event into an `event_outbox` table in the same transaction; a worker publishes unsent rows and marks them sent. Exactly the data committed is published.
- **Catch-up**: the consumer side periodically reconciles from the provider's API (as `acc-arnfar-center`'s organization mirror worker does).

Neither exists generically yet: adding one is a lane C design decision, not a detail of a feature task.

## 3. Consume idempotently

RabbitMQ delivers at least once, and retries re-deliver. Every handler must be safe to run twice:

- Key the effect on a **stable source id**: the provider's entity id plus the event (`pay_run:<id>:approved`), stored with a unique index in the consumer's table (`source_type`, `source_id`). A second delivery hits the unique index (`23505`) and is acknowledged as done.
- Or upsert to the provider's latest state (`ON CONFLICT ... DO UPDATE ... WHERE excluded.version > target.version`) for mirrors, so an old message cannot overwrite a newer one.
- Handle the effect in one transaction with the idempotency write.
- Validate `data` (shape and version) before acting; an unknown version is dead-lettered, not guessed.

```ts
import type { EventEnvelope } from "@arnfar-platform/shared";

type PayRunApproved = { payRunId: string; hofId: string; comId: string; branchId: string; periodEnd: string; totalNetLak: string };

export function makePayRunApprovedHandler(postFromPayroll: PostFromPayrollUseCase) {
  return async (event: EventEnvelope<PayRunApproved>): Promise<void> => {
    if (event.version !== 1) throw new Error(`pay_run.approved version ${event.version} not supported`);
    await postFromPayroll.execute({
      sourceType: "pay_run",
      sourceId: event.data.payRunId,
      tenant: { hofId: event.data.hofId, comId: event.data.comId, branchId: event.data.branchId },
      totalNetLak: BigInt(event.data.totalNetLak),
      correlationId: event.correlationId,
    });
  };
}
```

The use case returns early when the source id is already recorded. A throw means "retry": the shared consumer retries `maxRetries` times with a growing delay, then dead-letters. Throw only for transient failures; a message that can never succeed (bad shape, unknown tenant) is logged and dead-lettered at once.

## 4. Changing a payload

- Add fields; never rename, remove or change the meaning or unit of one in place.
- A breaking change is a new `version` (or a new routing key), published alongside the old one until every consumer listed in `contracts.md` has moved.
- Update `contracts.md` and both repos' service pages in the same piece of work (the platform's rule).

## 5. Tests

- Use case: the fake `EventPort` received exactly one publish, **after** the repository write, with the expected key and data; no publish when the transaction throws.
- Consumer: the same envelope twice → one effect; an old version after a new one → no overwrite; a bad shape → no effect and not retried forever.
- Library-level broker tests use `shared`'s `fakeAmqp.ts`; no test connects to a shared broker.

## 6. Checklist

- [ ] Exchange, routing key and queue follow the names above; the event is in `contracts.md`
- [ ] Published after commit, with `correlationId` = request id
- [ ] Money and ledger events have an outbox or catch-up path named in the plan
- [ ] Consumer idempotent on a stable source id (unique index) or versioned upsert
- [ ] Payload change is additive or a new version
