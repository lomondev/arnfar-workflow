import type { SupplierRepository } from "../../domain/repositories/SupplierRepository";
import { pagedList, toPage, type PagedList, type PageInput } from "../../lib/pagedList";
import { toSupplierDto, type SupplierDto } from "../dto/SupplierDto";

export class ListSuppliersUseCase {
  constructor(private readonly suppliers: SupplierRepository) {}

  async execute(companyId: string, input: PageInput): Promise<PagedList<SupplierDto>> {
    const page = toPage(input);
    const { rows, total } = await this.suppliers.list(companyId, page);
    return pagedList(rows.map(toSupplierDto), total, page);
  }
}
