import type { ReactNode } from "react";

interface EmptyStateProps {
  message: string;
  action?: ReactNode;
}

export function EmptyState({ message, action }: EmptyStateProps): ReactNode {
  return (
    <div className="flex flex-col items-center gap-3 p-(--spacing-page) text-sm text-text-tertiary">
      <p>{message}</p>
      {action}
    </div>
  );
}
