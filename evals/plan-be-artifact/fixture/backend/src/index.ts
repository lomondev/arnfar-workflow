import { Elysia } from "elysia";
import { errorHandler, healthRoutes, loadSecretsFromVault, requestLogger } from "@arnfar-platform/shared";

await loadSecretsFromVault([process.env.VAULT_SECRET_PATH ?? "secret/clinic/backend"]);
await import("./database");
const { supplierRoutes } = await import("./presentation/routes/supplierRoutes");

new Elysia()
  .use(errorHandler)
  .use(requestLogger)
  .use(healthRoutes)
  .use(supplierRoutes)
  .listen(Number(process.env.PORT ?? 3001));
