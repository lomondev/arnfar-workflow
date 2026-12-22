"use client";

import { createContext, useContext, type ReactNode } from "react";

const PermissionContext = createContext<ReadonlySet<string>>(new Set());

export function usePermission(permission: string): boolean {
  return useContext(PermissionContext).has(permission);
}

interface PermissionGateProps {
  permission: string;
  fallback?: ReactNode;
  children: ReactNode;
}

/** Renders children only for a user who holds the permission; `fallback` is the no-permission state. */
export function PermissionGate({ permission, fallback = null, children }: PermissionGateProps): ReactNode {
  return usePermission(permission) ? children : fallback;
}

export const PermissionProvider = PermissionContext.Provider;
