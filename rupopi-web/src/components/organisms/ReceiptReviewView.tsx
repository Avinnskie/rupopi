"use client";

import React, { useState } from "react";
import {
  ArrowLeft,
  Calendar,
  Check,
  Image as ImageIcon,
  Maximize2,
  StickyNote,
  Store,
  Tag,
  X,
} from "lucide-react";

import {
  EXPENSE_CATEGORIES,
  WALLET_THEME_STYLES,
  type ReceiptScanResult,
  type WalletModel,
} from "@/data";
import { PillButton, renderCategoryGlyph } from "@/components/atoms";
import {
  formatCompactRupiah,
  formatPlainNumber,
  formatRupiahInputLive,
  parseRupiahInput,
} from "@/lib/formatters";

interface ReceiptReviewViewProps {
  result: ReceiptScanResult;
  wallets: WalletModel[];
  initialTitle?: string;
  initialCategoryId?: string;
  onBackToCamera: () => void;
  onPickGallery: () => void;
  onSave: (payload: {
    walletId: string;
    title: string;
    merchant: string;
    categoryId: string;
    amount: number;
    discountAmount: number;
    occurredAt: string;
    note: string;
    items: ReceiptScanResult["items"];
    rawText: string;
  }) => Promise<void>;
}

export function ReceiptReviewView({
  result,
  wallets,
  initialTitle,
  initialCategoryId,
  onBackToCamera,
  onPickGallery,
  onSave,
}: ReceiptReviewViewProps) {
  const [amountText, setAmountText] = useState(
    result.totalAmount > 0 ? formatPlainNumber(result.totalAmount) : ""
  );
  const [merchant, setMerchant] = useState(
    initialTitle?.trim() || result.merchant || "Belanja Struk"
  );
  const [discountText, setDiscountText] = useState(
    result.discountAmount > 0 ? formatPlainNumber(result.discountAmount) : ""
  );
  const [dateValue, setDateValue] = useState(() => {
    const parsed = new Date(result.detectedDate);
    const d = Number.isNaN(parsed.getTime()) ? new Date() : parsed;
    const yyyy = d.getFullYear();
    const mm = String(d.getMonth() + 1).padStart(2, "0");
    const dd = String(d.getDate()).padStart(2, "0");
    return `${yyyy}-${mm}-${dd}`;
  });
  const [note, setNote] = useState("");
  const [categoryId, setCategoryId] = useState(
    initialCategoryId || result.categoryId || "groceries"
  );
  const [walletId, setWalletId] = useState(
    wallets.find((w) => w.isActive && !w.isFrozen)?.id ?? wallets[0]?.id ?? ""
  );
  const [zoomOpen, setZoomOpen] = useState(false);
  const [isSaving, setIsSaving] = useState(false);

  const numericAmount = parseRupiahInput(amountText);
  const numericDiscount = parseRupiahInput(discountText);
  const accuracyPct = Math.max(
    15,
    Math.min(99, Math.round(result.confidence * 100))
  );

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (numericAmount <= 0 || !walletId) return;
    setIsSaving(true);
    try {
      const occurredDate = new Date(`${dateValue}T12:00:00`);
      await onSave({
        walletId,
        title: merchant.trim() || "Belanja Struk",
        merchant: merchant.trim() || "Merchant",
        categoryId,
        amount: numericAmount,
        discountAmount: numericDiscount,
        occurredAt: Number.isNaN(occurredDate.getTime())
          ? new Date().toISOString()
          : occurredDate.toISOString(),
        note: note.trim(),
        items: result.items,
        rawText: result.rawText,
      });
    } finally {
      setIsSaving(false);
    }
  };

  return (
    <div className="min-h-[100dvh] bg-[#F5F6F2] flex flex-col">
      {/* Minimalist Top Bar */}
      <header className="sticky top-0 z-20 bg-[#F5F6F2]/92 backdrop-blur-md px-5 pt-safe">
        <div className="h-14 flex items-center justify-between gap-2">
          <button
            type="button"
            onClick={onBackToCamera}
            aria-label="Kembali ke kamera"
            className="w-10 h-10 rounded-full bg-white border border-[#E7EAE3] flex items-center justify-center text-[#111315] active:scale-95 transition-transform cursor-pointer"
          >
            <ArrowLeft className="w-5 h-5" />
          </button>

          <div className="text-center">
            <h1 className="text-[16px] font-extrabold tracking-[-0.02em] text-[#111315]">
              Tinjau Struk
            </h1>
            <p className="text-[11px] font-semibold text-[#7B838F]">
              Akurasi {accuracyPct}%
            </p>
          </div>

          <button
            type="button"
            onClick={onPickGallery}
            aria-label="Pilih foto lain dari galeri"
            className="w-10 h-10 rounded-full bg-white border border-[#E7EAE3] flex items-center justify-center text-[#111315] active:scale-95 transition-transform cursor-pointer"
          >
            <ImageIcon className="w-[18px] h-[18px]" />
          </button>
        </div>
      </header>

      <form
        onSubmit={handleSubmit}
        className="flex-1 px-5 pb-28 pt-3 space-y-5 max-w-[520px] w-full mx-auto"
      >
        {/* Hero Centered Editable Amount */}
        <div className="py-2 text-center">
          <p className="text-[11px] font-bold uppercase tracking-[0.12em] text-[#7B838F]">
            Total Bayar
          </p>
          <div className="mt-1 flex items-baseline justify-center gap-1.5">
            <span className="text-xl font-bold text-[#7B838F]">Rp</span>
            <input
              type="text"
              inputMode="numeric"
              value={amountText}
              onChange={(e) =>
                setAmountText(formatRupiahInputLive(e.target.value))
              }
              placeholder="0"
              aria-label="Nominal total belanja"
              className="w-full max-w-[260px] bg-transparent text-center text-[38px] font-extrabold tracking-[-0.03em] text-[#111315] placeholder:text-[#7B838F]/40 outline-none tabular-nums-rupopi"
            />
          </div>
          {numericDiscount > 0 && (
            <span className="mt-1 inline-flex items-center gap-1 rounded-full bg-[#D8F5E5] px-3 py-1 text-[11px] font-bold text-[#15803D]">
              <Tag className="w-3 h-3" /> Hemat voucher{" "}
              {formatCompactRupiah(numericDiscount)}
            </span>
          )}
        </div>

        {/* Compact Zoomable Receipt Strip */}
        {result.imageDataUrl && (
          <button
            type="button"
            onClick={() => setZoomOpen(true)}
            className="w-full flex items-center gap-3 rounded-2xl bg-white border border-[#E7EAE3] p-2.5 text-left hover:bg-[#F8F9F6] transition-colors cursor-pointer"
          >
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img
              src={result.imageDataUrl}
              alt="Foto struk yang dipindai"
              className="w-12 h-12 rounded-xl object-cover border border-[#E7EAE3] shrink-0"
            />
            <div className="min-w-0 flex-1">
              <p className="text-xs font-bold text-[#111315]">
                Foto struk terlampir
              </p>
              <p className="text-[11px] text-[#7B838F]">
                Ketuk untuk memperbesar dan cek ulang angka
              </p>
            </div>
            <Maximize2 className="w-4 h-4 text-[#7B838F] shrink-0 mr-1" />
          </button>
        )}

        {/* Hairline Grouped Editable Fields Card */}
        <div className="rounded-[22px] bg-white border border-[#E7EAE3] divide-y divide-[#F1F3EE] overflow-hidden">
          <label className="flex items-center gap-3 px-4 py-3.5">
            <Store className="w-4 h-4 text-[#7B838F] shrink-0" />
            <span className="text-xs font-semibold text-[#7B838F] w-24 shrink-0">
              Merchant
            </span>
            <input
              type="text"
              value={merchant}
              onChange={(e) => setMerchant(e.target.value)}
              placeholder="Nama toko atau resto"
              className="w-full bg-transparent text-right text-[13.5px] font-bold text-[#111315] outline-none placeholder:text-[#7B838F]/50"
            />
          </label>

          <label className="flex items-center gap-3 px-4 py-3.5">
            <Calendar className="w-4 h-4 text-[#7B838F] shrink-0" />
            <span className="text-xs font-semibold text-[#7B838F] w-24 shrink-0">
              Tanggal
            </span>
            <input
              type="date"
              value={dateValue}
              onChange={(e) => setDateValue(e.target.value)}
              className="w-full bg-transparent text-right text-[13.5px] font-bold text-[#111315] outline-none"
            />
          </label>

          <label className="flex items-center gap-3 px-4 py-3.5">
            <Tag className="w-4 h-4 text-[#15803D] shrink-0" />
            <span className="text-xs font-semibold text-[#7B838F] w-24 shrink-0">
              Hemat Diskon
            </span>
            <div className="flex items-center justify-end gap-1 flex-1">
              <span className="text-xs font-bold text-[#7B838F]">Rp</span>
              <input
                type="text"
                inputMode="numeric"
                value={discountText}
                onChange={(e) =>
                  setDiscountText(formatRupiahInputLive(e.target.value))
                }
                placeholder="0"
                className="w-28 bg-transparent text-right text-[13.5px] font-bold text-[#15803D] outline-none tabular-nums-rupopi placeholder:text-[#7B838F]/50"
              />
            </div>
          </label>

          <label className="flex items-center gap-3 px-4 py-3.5">
            <StickyNote className="w-4 h-4 text-[#7B838F] shrink-0" />
            <span className="text-xs font-semibold text-[#7B838F] w-24 shrink-0">
              Catatan
            </span>
            <input
              type="text"
              value={note}
              onChange={(e) => setNote(e.target.value)}
              placeholder="Opsional"
              className="w-full bg-transparent text-right text-[13.5px] font-semibold text-[#111315] outline-none placeholder:text-[#7B838F]/50"
            />
          </label>
        </div>

        {/* Kategori Single-Row Horizontal Pills */}
        <div>
          <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F] mb-2">
            Kategori
          </p>
          <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pb-1">
            {EXPENSE_CATEGORIES.filter((c) => c.id !== "savings_out").map(
              (cat) => {
                const active = cat.id === categoryId;
                return (
                  <button
                    key={cat.id}
                    type="button"
                    onClick={() => setCategoryId(cat.id)}
                    className={[
                      "shrink-0 inline-flex items-center gap-2 rounded-full px-3.5 py-2 text-xs font-bold border transition-all cursor-pointer",
                      active
                        ? "bg-[#111315] text-white border-[#111315]"
                        : "bg-white text-[#111315] border-[#E7EAE3] hover:bg-[#F8F9F6]",
                    ].join(" ")}
                  >
                    <span
                      style={{ color: active ? "#D4F872" : cat.color }}
                      className="flex items-center"
                    >
                      {renderCategoryGlyph(cat.iconKey, "w-3.5 h-3.5")}
                    </span>
                    <span>{cat.label}</span>
                  </button>
                );
              }
            )}
          </div>
        </div>

        {/* Bayar Dari Horizontal Pills */}
        <div>
          <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F] mb-2">
            Bayar Dari
          </p>
          <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pb-1">
            {wallets.map((w) => {
              const active = w.id === walletId;
              const accent = WALLET_THEME_STYLES[w.themeKey].accent;
              return (
                <button
                  key={w.id}
                  type="button"
                  disabled={w.isFrozen}
                  onClick={() => setWalletId(w.id)}
                  className={[
                    "shrink-0 inline-flex items-center gap-2 rounded-full px-3.5 py-2 text-xs font-bold border transition-all cursor-pointer disabled:opacity-40",
                    active
                      ? "bg-[#111315] text-white border-[#111315]"
                      : "bg-white text-[#111315] border-[#E7EAE3]",
                  ].join(" ")}
                >
                  <span
                    className="w-2.5 h-2.5 rounded-full shrink-0"
                    style={{ backgroundColor: accent }}
                  />
                  <span>{w.name}</span>
                </button>
              );
            })}
          </div>
        </div>

        {/* Optional Parsed Receipt Line Items */}
        {result.items.length > 0 && (
          <div>
            <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F] mb-2">
              Rincian Item ({result.items.length})
            </p>
            <div className="rounded-[20px] bg-white border border-[#E7EAE3] divide-y divide-[#F1F3EE]">
              {result.items.map((item, idx) => (
                <div
                  key={`${item.name}-${idx}`}
                  className="flex items-center justify-between gap-3 px-4 py-3 text-xs"
                >
                  <span className="font-semibold text-[#111315] truncate">
                    {item.quantity}x {item.name}
                  </span>
                  <span className="font-extrabold text-[#111315] tabular-nums-rupopi shrink-0">
                    {formatCompactRupiah(item.price)}
                  </span>
                </div>
              ))}
            </div>
          </div>
        )}

        {/* Sticky Bottom CTA */}
        <div className="fixed bottom-0 inset-x-0 z-20 bg-[#F5F6F2]/92 backdrop-blur-md border-t border-[#E7EAE3] px-5 pt-3 pb-safe">
          <div className="max-w-[520px] mx-auto pb-2">
            <PillButton
              type="submit"
              label="Simpan Pengeluaran"
              icon={<Check className="w-4 h-4" />}
              variant="lime"
              expand
              isLoading={isSaving}
              disabled={numericAmount <= 0 || !walletId}
            />
          </div>
        </div>
      </form>

      {/* Fullscreen Zoom Photo Modal */}
      {zoomOpen && result.imageDataUrl && (
        <div
          onClick={() => setZoomOpen(false)}
          className="fixed inset-0 z-50 bg-black/90 flex flex-col items-center justify-center p-4"
        >
          <button
            type="button"
            onClick={() => setZoomOpen(false)}
            aria-label="Tutup pratinjau struk"
            className="absolute top-5 right-5 mt-safe w-10 h-10 rounded-full bg-white/15 text-white flex items-center justify-center cursor-pointer"
          >
            <X className="w-5 h-5" />
          </button>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img
            src={result.imageDataUrl}
            alt="Struk diperbesar"
            className="max-h-[82dvh] max-w-full rounded-2xl object-contain"
          />
        </div>
      )}
    </div>
  );
}
