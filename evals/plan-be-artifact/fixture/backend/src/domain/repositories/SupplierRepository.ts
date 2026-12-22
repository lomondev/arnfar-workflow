import type { Page } from "../../lib/pagedList";
import type { Supplier } from "../entities/Supplier";

export interface SupplierRepository {
  findById(companyId: string, id: string): Promise<Supplier | null>;
  list(companyId: string, page: Page): Promise<{ rows: Supplier[]; total: number }>;
}
