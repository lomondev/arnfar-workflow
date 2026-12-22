import { describe, expect, test } from "bun:test";
import { Supplier } from "../../domain/entities/Supplier";
import type { SupplierRepository } from "../../domain/repositories/SupplierRepository";
import { ListSuppliersUseCase } from "./ListSuppliersUseCase";

const now = new Date("2026-12-20T00:00:00Z");

function fakeRepo(rows: Supplier[]): SupplierRepository {
  return {
    findById: async (companyId, id) => rows.find((r) => r.props.companyId === companyId && r.props.id === id) ?? null,
    list: async (companyId, page) => {
      const own = rows.filter((r) => r.props.companyId === companyId);
      return { rows: own.slice(page.offset, page.offset + page.limit), total: own.length };
    },
  };
}

describe("ListSuppliersUseCase", () => {
  const cases = [
    { name: "own company only", company: "c1", want: 2 },
    { name: "other company", company: "c2", want: 1 },
    { name: "unknown company", company: "c9", want: 0 },
  ];
  const rows = [
    Supplier.create({ companyId: "c1", name: "Lao Pharma" }, now),
    Supplier.create({ companyId: "c1", name: "Mekong Med" }, now),
    Supplier.create({ companyId: "c2", name: "Vientiane Supply" }, now),
  ];
  for (const c of cases) {
    test(c.name, async () => {
      const out = await new ListSuppliersUseCase(fakeRepo(rows)).execute(c.company, {});
      expect(out.total).toBe(c.want);
    });
  }
});
