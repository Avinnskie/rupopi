"use client";

import React from "react";
import { AuthProvider } from "./AuthProvider";
import { FinanceProvider } from "./FinanceProvider";

export function RupopiProviders({ children }: { children: React.ReactNode }) {
  return (
    <AuthProvider>
      <FinanceProvider>{children}</FinanceProvider>
    </AuthProvider>
  );
}
