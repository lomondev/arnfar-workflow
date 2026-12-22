import { ForbiddenError } from "../../core/errors/AppError";

export interface AuthUser {
  id: string;
  companyId: string;
  permissions: string[];
}

/** Throws ForbiddenError unless the signed-in user holds the permission. */
export function requirePermission(user: AuthUser, permission: string): void {
  if (!user.permissions.includes(permission)) throw new ForbiddenError(permission);
}
