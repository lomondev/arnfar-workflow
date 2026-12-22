import { index, pgTable, text, timestamp, uuid } from "drizzle-orm/pg-core";

export const supplier = pgTable(
  "supplier",
  {
    id: uuid("id").primaryKey(),
    companyId: uuid("company_id").notNull(),
    name: text("name").notNull(),
    phone: text("phone"),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index("supplier_company_name_idx").on(t.companyId, t.name)],
);

export type SupplierRow = typeof supplier.$inferSelect;
