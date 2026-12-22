import { useQuery, type UseQueryResult } from "@tanstack/react-query";

export interface Customer {
  id: string;
  name: string;
  phone: string | null;
  province: string;
}

async function fetchCustomers(): Promise<Customer[]> {
  const res = await fetch("/api/customers");
  if (!res.ok) throw new Error(`customers: ${res.status}`);
  return (await res.json()) as Customer[];
}

export function useCustomers(): UseQueryResult<Customer[]> {
  return useQuery({ queryKey: ["customers", "list"], queryFn: fetchCustomers });
}
