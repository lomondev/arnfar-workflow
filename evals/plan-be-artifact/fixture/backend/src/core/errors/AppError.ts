export type ErrorCode = "NOT_FOUND" | "FORBIDDEN" | "VALIDATION" | "CONFLICT";

export class AppError extends Error {
  constructor(
    readonly code: ErrorCode,
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

export class NotFoundError extends AppError {
  constructor(what: string) {
    super("NOT_FOUND", 404, `${what} not found`);
  }
}

export class ForbiddenError extends AppError {
  constructor(permission: string) {
    super("FORBIDDEN", 403, `missing permission ${permission}`);
  }
}

export class ValidationError extends AppError {
  constructor(message: string) {
    super("VALIDATION", 422, message);
  }
}
