"use client";

import type { ReactNode } from "react";
import { Plus } from "@untitledui/icons";
import { useTranslations } from "next-intl";
import { Button } from "react-aria-components";
import { PermissionGate } from "@/core/permissions/PermissionGate";
import { CardTable, type CardTableColumn } from "@/shared/components/CardTable";
import { EmptyState } from "@/shared/components/EmptyState";
import { ErrorState } from "@/shared/components/ErrorState";
import { PageHeader } from "@/shared/components/PageHeader";
import { useCustomers, type Customer } from "../api/useCustomers";

export function CustomerListPage(): ReactNode {
  const t = useTranslations();
  const customers = useCustomers();
  const columns: CardTableColumn<Customer>[] = [
    { id: "name", header: t("customers.columns.name"), cell: (c) => c.name },
    { id: "phone", header: t("customers.columns.phone"), cell: (c) => c.phone ?? "-" },
    { id: "province", header: t("customers.columns.province"), cell: (c) => c.province },
  ];

  return (
    <PermissionGate permission="customer.read" fallback={<EmptyState message={t("common.noPermission")} />}>
      <PageHeader
        title={t("customers.title")}
        primary={
          <Button>
            <Plus aria-hidden /> {t("customers.new")}
          </Button>
        }
      />
      {customers.isError ? (
        <ErrorState message={t("common.loadFailed")} retryLabel={t("common.retry")} onRetry={() => void customers.refetch()} />
      ) : customers.data?.length === 0 ? (
        <EmptyState message={t("customers.empty")} />
      ) : (
        <CardTable label={t("customers.title")} columns={columns} rows={customers.data ?? []} loading={customers.isPending} />
      )}
    </PermissionGate>
  );
}
