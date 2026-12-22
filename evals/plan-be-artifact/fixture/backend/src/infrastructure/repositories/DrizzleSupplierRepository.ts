import { and, asc, count, eq } from "drizzle-orm";
import type { Db } from "../../database";
import { supplier, type SupplierRow } from "../../database/schema";
import { Supplier } from "../../domain/entities/Supplier";
import type { SupplierRepository } from "../../domain/repositories/SupplierRepository";
import type { Page } from "../../lib/pagedList";

function toDomain(row: SupplierRow): Supplier {
  return Supplier.reconstitute({ id: row.id, companyId: row.companyId, name: row.name, phone: row.phone, createdAt: row.createdAt });
}

export class DrizzleSupplierRepository implements SupplierRepository {
  constructor(private readonly db: Db) {}

  async findById(companyId: string, id: string): Promise<Supplier | null> {
    const rows = await this.db
      .select()
      .from(supplier)
      .where(and(eq(supplier.companyId, companyId), eq(supplier.id, id)))
      .limit(1);
    return rows[0] ? toDomain(rows[0]) : null;
  }

  async list(companyId: string, page: Page): Promise<{ rows: Supplier[]; total: number }> {
    const where = eq(supplier.companyId, companyId);
    const [rows, totals] = await Promise.all([
      this.db.select().from(supplier).where(where).orderBy(asc(supplier.name), asc(supplier.id)).limit(page.limit).offset(page.offset),
      this.db.select({ n: count() }).from(supplier).where(where),
    ]);
    return { rows: rows.map(toDomain), total: totals[0]?.n ?? 0 };
  }
}
