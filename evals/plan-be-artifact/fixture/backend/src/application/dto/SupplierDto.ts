import type { Supplier } from "../../domain/entities/Supplier";

export interface SupplierDto {
  id: string;
  name: string;
  phone: string | null;
  createdAt: string;
}

export function toSupplierDto(s: Supplier): SupplierDto {
  return { id: s.props.id, name: s.props.name, phone: s.props.phone, createdAt: s.props.createdAt.toISOString() };
}
