import type { ReactNode } from "react";

interface PageHeaderProps {
  title: string;
  /** One primary action at most; other actions go into `secondary`. */
  primary?: ReactNode;
  secondary?: ReactNode;
}

export function PageHeader({ title, primary, secondary }: PageHeaderProps): ReactNode {
  return (
    <header className="flex items-center justify-between gap-4 p-(--spacing-page)">
      <h1 className="text-display-xs text-text-primary">{title}</h1>
      <div className="flex items-center gap-3">
        {secondary}
        {primary}
      </div>
    </header>
  );
}
