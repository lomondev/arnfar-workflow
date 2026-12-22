import type { ReactNode } from "react";
import { Cell, Column, Row, Table, TableBody, TableHeader } from "react-aria-components";

export interface CardTableColumn<T> {
  id: string;
  header: string;
  cell: (row: T) => ReactNode;
}

interface CardTableProps<T extends { id: string }> {
  label: string;
  columns: CardTableColumn<T>[];
  rows: T[];
  loading?: boolean;
}

/** The table of every list page: a card with a header row; rows become cards below the compact width. */
export function CardTable<T extends { id: string }>({ label, columns, rows, loading = false }: CardTableProps<T>): ReactNode {
  return (
    <div className="rounded-md border border-border-secondary bg-bg-primary" aria-busy={loading}>
      <Table aria-label={label}>
        <TableHeader columns={columns}>{(c) => <Column isRowHeader={c.id === columns[0]?.id}>{c.header}</Column>}</TableHeader>
        <TableBody items={rows}>{(row) => <Row columns={columns}>{(c) => <Cell>{c.cell(row)}</Cell>}</Row>}</TableBody>
      </Table>
    </div>
  );
}
