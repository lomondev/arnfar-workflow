import { Elysia } from "elysia";
import { serviceAuth } from "@arnfar-platform/shared";
import { ListSuppliersUseCase } from "../../application/usecases/ListSuppliersUseCase";
import { db } from "../../database";
import { DrizzleSupplierRepository } from "../../infrastructure/repositories/DrizzleSupplierRepository";
import { SupplierController } from "../controllers/SupplierController";
import { listSuppliersQuery } from "../validation/supplierSchemas";

const controller = new SupplierController(new ListSuppliersUseCase(new DrizzleSupplierRepository(db)));

export const supplierRoutes = new Elysia({ prefix: "/suppliers" })
  .use(serviceAuth)
  .get("/", ({ user, query }) => controller.list(user, query), { query: listSuppliersQuery });
