"use client";

import React from "react";
import { AlertTriangle, Bell, CheckCircle2, X } from "lucide-react";

import type { FinanceAlert } from "@/components/providers";

interface AlertsCenterModalProps {
  alerts: FinanceAlert[];
  onClose: () => void;
}

export function AlertsCenterModal({ alerts, onClose }: AlertsCenterModalProps) {
  return (
    <div
      className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center"
      onClick={onClose}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className="animate-slide-up w-full max-w-[460px] rounded-t-[28px] sm:rounded-[28px] bg-white p-5 pb-safe max-h-[82dvh] overflow-y-auto shadow-2xl"
      >
        <div className="flex items-center justify-between gap-2 pb-3 border-b border-[#F1F3EE]">
          <div className="flex items-center gap-2">
            <Bell className="w-5 h-5 text-[#111315]" />
            <h2 className="text-base font-extrabold text-[#111315]">
              Pengingat & Peringatan
            </h2>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Tutup notifikasi"
            className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
          >
            <X className="w-4 h-4" />
          </button>
        </div>

        {alerts.length === 0 ? (
          <div className="py-10 text-center">
            <div className="w-12 h-12 mx-auto rounded-2xl bg-[#D8F5E5] text-[#15803D] flex items-center justify-center">
              <CheckCircle2 className="w-6 h-6" />
            </div>
            <p className="mt-3 text-sm font-extrabold text-[#111315]">
              Semua rencana aman terkendali
            </p>
            <p className="mt-1 text-xs text-[#7B838F]">
              Tidak ada budget yang terlampaui atau tagihan mendesak saat ini.
            </p>
          </div>
        ) : (
          <div className="mt-4 space-y-2.5 pb-2">
            {alerts.map((alert) => (
              <div
                key={alert.id}
                className={[
                  "rounded-2xl p-3.5 border flex items-start gap-3",
                  alert.isCritical
                    ? "bg-[#FEF2F2] border-[#FECACA]"
                    : "bg-[#FFFBEB] border-[#FDE68A]",
                ].join(" ")}
              >
                <AlertTriangle
                  className={[
                    "w-4 h-4 mt-0.5 shrink-0",
                    alert.isCritical ? "text-[#DC2626]" : "text-[#D97706]",
                  ].join(" ")}
                />
                <div className="min-w-0">
                  <p className="text-xs font-extrabold text-[#111315]">
                    {alert.title}
                  </p>
                  <p className="mt-0.5 text-xs text-[#4B5563] leading-relaxed">
                    {alert.subtitle}
                  </p>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
