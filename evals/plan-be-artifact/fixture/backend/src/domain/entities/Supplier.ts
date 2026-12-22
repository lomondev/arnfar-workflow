import { ValidationError } from "../../core/errors/AppError";

export interface SupplierProps {
  id: string;
  companyId: string;
  name: string;
  phone: string | null;
  createdAt: Date;
}

export class Supplier {
  private constructor(readonly props: SupplierProps) {}

  static create(input: { companyId: string; name: string; phone?: string | null }, now: Date): Supplier {
    const name = input.name.trim();
    if (name.length === 0 || name.length > 200) throw new ValidationError("name must be 1 to 200 characters");
    return new Supplier({ id: crypto.randomUUID(), companyId: input.companyId, name, phone: input.phone ?? null, createdAt: now });
  }

  static reconstitute(props: SupplierProps): Supplier {
    return new Supplier(props);
  }
}
