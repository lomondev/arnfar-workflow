import type { SupplierDto } from "../../application/dto/SupplierDto";
import type { ListSuppliersUseCase } from "../../application/usecases/ListSuppliersUseCase";
import type { PagedList, PageInput } from "../../lib/pagedList";
import { requirePermission, type AuthUser } from "../middleware/requirePermission";

export class SupplierController {
  constructor(private readonly listSuppliers: ListSuppliersUseCase) {}

  list(user: AuthUser, query: PageInput): Promise<PagedList<SupplierDto>> {
    requirePermission(user, "supplier.read");
    return this.listSuppliers.execute(user.companyId, query);
  }
}
