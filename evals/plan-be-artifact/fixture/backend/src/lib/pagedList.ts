export interface PageInput {
  page?: number;
  pageSize?: number;
}

export interface Page {
  limit: number;
  offset: number;
  page: number;
  pageSize: number;
}

export interface PagedList<T> {
  data: T[];
  page: number;
  pageSize: number;
  total: number;
}

const DEFAULT_PAGE_SIZE = 20;
const MAX_PAGE_SIZE = 100;

export function toPage(input: PageInput): Page {
  const page = Math.max(1, Math.trunc(input.page ?? 1));
  const pageSize = Math.min(MAX_PAGE_SIZE, Math.max(1, Math.trunc(input.pageSize ?? DEFAULT_PAGE_SIZE)));
  return { limit: pageSize, offset: (page - 1) * pageSize, page, pageSize };
}

export function pagedList<T>(data: T[], total: number, p: Page): PagedList<T> {
  return { data, page: p.page, pageSize: p.pageSize, total };
}
