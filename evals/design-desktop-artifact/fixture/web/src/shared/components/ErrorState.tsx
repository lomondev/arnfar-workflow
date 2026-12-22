import type { ReactNode } from "react";
import { Button } from "react-aria-components";

interface ErrorStateProps {
  message: string;
  retryLabel: string;
  onRetry: () => void;
}

export function ErrorState({ message, retryLabel, onRetry }: ErrorStateProps): ReactNode {
  return (
    <div role="alert" className="flex flex-col items-center gap-3 p-(--spacing-page) text-sm text-error-primary">
      <p>{message}</p>
      <Button onPress={onRetry}>{retryLabel}</Button>
    </div>
  );
}
