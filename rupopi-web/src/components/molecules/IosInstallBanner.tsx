"use client";

import React from "react";
import { Download, PlusSquare, Share, Smartphone, X } from "lucide-react";

import { GlassSurface, PillButton } from "@/components/atoms";

interface IosInstallBannerProps {
  isIosSafari: boolean;
  canPromptNative: boolean;
  onInstallNative: () => void;
  onDismiss: () => void;
}

export function IosInstallBanner({
  isIosSafari,
  canPromptNative,
  onInstallNative,
  onDismiss,
}: IosInstallBannerProps) {
  return (
    <GlassSurface className="p-4 border-[#111315]/10 bg-gradient-to-br from-white via-[#F9FBF4] to-[#F3F8E8]">
      <div className="flex items-start gap-3">
        <div className="w-10 h-10 rounded-2xl bg-[#111315] text-[#D4F872] flex items-center justify-center shrink-0">
          <Smartphone className="w-5 h-5" />
        </div>
        <div className="min-w-0 flex-1">
          <div className="flex items-start justify-between gap-2">
            <p className="text-[13.5px] font-extrabold text-[#111315]">
              Pasang Rupopi di Layar Utama
            </p>
            <button
              type="button"
              onClick={onDismiss}
              aria-label="Tutup panduan pasang"
              className="p-1 -mr-1 -mt-1 rounded-full text-[#7B838F] hover:text-[#111315] cursor-pointer"
            >
              <X className="w-4 h-4" />
            </button>
          </div>
          {isIosSafari ? (
            <div className="mt-1.5 space-y-1.5 text-xs text-[#4B5563]">
              <p className="leading-relaxed">
                Nikmati tampilan penuh layaknya aplikasi native di iPhone tanpa App Store:
              </p>
              <div className="flex flex-wrap items-center gap-1.5 text-[11.5px] font-semibold text-[#111315]">
                <span className="inline-flex items-center gap-1 rounded-full bg-white border border-[#E7EAE3] px-2.5 py-1">
                  1. Ketuk <Share className="w-3.5 h-3.5 text-[#1D6FE0]" /> Share
                </span>
                <span className="inline-flex items-center gap-1 rounded-full bg-white border border-[#E7EAE3] px-2.5 py-1">
                  2. Pilih <PlusSquare className="w-3.5 h-3.5 text-[#111315]" /> Tambah ke Layar Utama
                </span>
              </div>
            </div>
          ) : (
            <div className="mt-1.5 space-y-2.5">
              <p className="text-xs text-[#4B5563] leading-relaxed">
                Pasang aplikasi web Rupopi agar dapat dibuka cepat dari layar utama dengan mode penuh.
              </p>
              {canPromptNative && (
                <PillButton
                  label="Pasang Sekarang"
                  icon={<Download className="w-3.5 h-3.5" />}
                  variant="darkSolid"
                  compact
                  onClick={onInstallNative}
                />
              )}
            </div>
          )}
        </div>
      </div>
    </GlassSurface>
  );
}
