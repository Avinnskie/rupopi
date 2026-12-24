"use client";

import React, { useMemo, useState } from "react";
import {
  BookmarkPlus,
  FlaskConical,
  ScanLine,
  Sparkles,
  X,
} from "lucide-react";

import { EXPENSE_CATEGORIES, type ScannerPrefillDraft } from "@/data";
import { AppInput, CurrencyInput, PillButton, StatusBadge } from "@/components/atoms";
import {
  simulateTryFirst,
  type SafeToSpendSummary,
} from "@/lib/financePlannerEngine";
import {
  formatCompactRupiah,
  formatPlainNumber,
  formatRupiah,
  parseRupiahInput,
  shortDate,
} from "@/lib/formatters";

interface TryFirstSimulatorModalProps {
  safeToSpendSummary: SafeToSpendSummary;
  onClose: () => void;
  onSavePlanned: (payload: {
    title: string;
    categoryId: string;
    price: number;
    alternativePrice?: number | null;
    reviewDate: string;
    note?: string | null;
  }) => Promise<void>;
  onProceedToScan: (draft: ScannerPrefillDraft) => void;
}

export function TryFirstSimulatorModal({
  safeToSpendSummary,
  onClose,
  onSavePlanned,
  onProceedToScan,
}: TryFirstSimulatorModalProps) {
  const [itemTitle, setItemTitle] = useState("");
  const [priceText, setPriceText] = useState("");
  const [altPriceText, setAltPriceText] = useState("");
  const [categoryId, setCategoryId] = useState("shopping");
  const [isSaving, setIsSaving] = useState(false);

  const itemPrice = parseRupiahInput(priceText);
  const altPrice = parseRupiahInput(altPriceText);

  const sim = useMemo(
    () =>
      simulateTryFirst({
        safeToSpend: safeToSpendSummary.safeToSpend,
        itemPrice,
        alternativePrice: altPrice > 0 ? altPrice : null,
      }),
    [altPrice, itemPrice, safeToSpendSummary.safeToSpend]
  );

  const handleSavePlan = async () => {
    if (itemPrice <= 0) return;
    setIsSaving(true);
    try {
      await onSavePlanned({
        title: itemTitle.trim() || "Rencana Belanja",
        categoryId,
        price: itemPrice,
        alternativePrice: altPrice > 0 ? altPrice : null,
        reviewDate: safeToSpendSummary.nextAllowanceDate.toISOString(),
        note: sim.isAffordable
          ? "Masuk dalam batas sisa aman"
          : `Ditunda karena kurang ${formatRupiah(sim.shortfall)}`,
      });
      onClose();
    } finally {
      setIsSaving(false);
    }
  };

  const handleScanNow = () => {
    const chosenPrice =
      !sim.isAffordable && altPrice > 0 && sim.isAlternativeAffordable
        ? altPrice
        : itemPrice;
    onProceedToScan({
      title: itemTitle.trim() || "Belanja Rencana",
      categoryId,
      expectedPrice: chosenPrice,
    });
    onClose();
  };

  return (
    <div
      className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center"
      onClick={onClose}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className="animate-slide-up w-full max-w-[460px] rounded-t-[30px] sm:rounded-[30px] bg-white max-h-[90dvh] flex flex-col overflow-hidden shadow-2xl"
      >
        <div className="px-5 pt-4 pb-3 border-b border-[#F1F3EE] flex items-center justify-between">
          <div className="flex items-center gap-2">
            <span className="w-8 h-8 rounded-xl bg-[#D4F872] text-[#111315] flex items-center justify-center">
              <FlaskConical className="w-4 h-4" />
            </span>
            <div>
              <h2 className="text-base font-extrabold text-[#111315]">
                Coba Dulu
              </h2>
              <p className="text-[11px] font-medium text-[#7B838F]">
                Simulasi sebelum belanja agar rencana tetap aman
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Tutup simulasi"
            className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
          >
            <X className="w-4 h-4" />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto px-5 py-4 space-y-4">
          {/* Current Safe to Spend Summary */}
          <div className="rounded-2xl bg-[#F5F6F2] p-3.5 flex items-center justify-between gap-3">
            <div>
              <p className="text-[11px] font-semibold text-[#7B838F]">
                Sisa Aman hingga {shortDate(safeToSpendSummary.nextAllowanceDate)}
              </p>
              <p className="text-lg font-extrabold text-[#111315] tabular-nums-rupopi">
                {formatRupiah(safeToSpendSummary.safeToSpend)}
              </p>
            </div>
            <StatusBadge
              label={`${safeToSpendSummary.daysUntilAllowance} hari lagi`}
              tone={safeToSpendSummary.isDeficit ? "danger" : "positive"}
            />
          </div>

          <AppInput
            label="Barang / Pengeluaran yang Ingin Dicoba"
            value={itemTitle}
            onChange={(e) => setItemTitle(e.target.value)}
            placeholder="Contoh: Sepatu olahraga atau makan di luar"
          />

          <CurrencyInput
            label="Harga Rencana Awal"
            value={priceText}
            onChange={setPriceText}
            placeholder="120.000"
          />

          {/* Category Quick Selector */}
          <div>
            <p className="text-xs font-semibold text-[#7B838F] mb-1.5">
              Kategori
            </p>
            <div className="flex items-center gap-1.5 overflow-x-auto no-scrollbar pb-1">
              {EXPENSE_CATEGORIES.filter((c) => c.id !== "savings_out").map(
                (cat) => (
                  <button
                    key={cat.id}
                    type="button"
                    onClick={() => setCategoryId(cat.id)}
                    className={[
                      "shrink-0 rounded-full px-3 py-1.5 text-xs font-bold border cursor-pointer",
                      cat.id === categoryId
                        ? "bg-[#111315] text-white border-[#111315]"
                        : "bg-white text-[#4B5563] border-[#E7EAE3]",
                    ].join(" ")}
                  >
                    {cat.label}
                  </button>
                )
              )}
            </div>
          </div>

          {/* Live Impact Result */}
          {itemPrice > 0 && (
            <div
              className={[
                "rounded-2xl p-4 border",
                sim.isAffordable
                  ? "bg-[#F0FDF4] border-[#BBF7D0]"
                  : "bg-[#FEF2F2] border-[#FECACA]",
              ].join(" ")}
            >
              <div className="flex items-center justify-between gap-2">
                <p className="text-xs font-extrabold text-[#111315]">
                  {sim.isAffordable
                    ? "Aman dibeli sekarang"
                    : `Rencana kurang ${formatRupiah(sim.shortfall)}`}
                </p>
                <StatusBadge
                  label={sim.isAffordable ? "Aman" : "Kurang"}
                  tone={sim.isAffordable ? "positive" : "danger"}
                />
              </div>
              <p className="mt-1 text-xs text-[#4B5563] leading-relaxed">
                {sim.isAffordable
                  ? `Setelah membeli, masih tersisa ${formatRupiah(sim.remainingIfBuy)} sampai kiriman berikutnya.`
                  : "Coba bandingkan opsi lebih hemat di bawah atau simpan untuk ditinjau saat kiriman masuk."}
              </p>

              {!sim.isAffordable && sim.suggestedAlternativePrice > 0 && (
                <button
                  type="button"
                  onClick={() =>
                    setAltPriceText(
                      formatPlainNumber(sim.suggestedAlternativePrice)
                    )
                  }
                  className="mt-2.5 inline-flex items-center gap-1.5 rounded-full bg-white border border-[#E7EAE3] px-3 py-1.5 text-xs font-bold text-[#111315] cursor-pointer hover:bg-[#F8F9F6]"
                >
                  <Sparkles className="w-3.5 h-3.5 text-[#15803D]" />
                  Coba alternatif aman {formatCompactRupiah(sim.suggestedAlternativePrice)}
                </button>
              )}
            </div>
          )}

          {/* Optional Alternative Price Input */}
          <div>
            <CurrencyInput
              label="Bandingkan Harga Alternatif (opsional)"
              value={altPriceText}
              onChange={setAltPriceText}
              placeholder={
                sim.suggestedAlternativePrice > 0
                  ? formatPlainNumber(sim.suggestedAlternativePrice)
                  : "65.000"
              }
            />
            {sim.alternativePrice !== null && (
              <p
                className={[
                  "mt-1.5 text-xs font-bold",
                  sim.isAlternativeAffordable
                    ? "text-[#15803D]"
                    : "text-[#DC2626]",
                ].join(" ")}
              >
                {sim.isAlternativeAffordable
                  ? `Pilihan ${formatCompactRupiah(sim.alternativePrice)} menyisakan ${formatRupiah(sim.remainingIfAlternative ?? 0)}.`
                  : `Alternatif ini masih kurang ${formatRupiah(Math.abs(sim.remainingIfAlternative ?? 0))}.`}
              </p>
            )}
          </div>
        </div>

        <div className="px-5 pt-3 pb-safe border-t border-[#F1F3EE] bg-white">
          <div className="pb-2 grid grid-cols-2 gap-2.5">
            <PillButton
              label="Simpan Rencana"
              icon={<BookmarkPlus className="w-4 h-4" />}
              variant="light"
              compact
              expand
              isLoading={isSaving}
              disabled={itemPrice <= 0}
              onClick={handleSavePlan}
            />
            <PillButton
              label="Lanjut Scan Struk"
              icon={<ScanLine className="w-4 h-4" />}
              variant="lime"
              compact
              expand
              disabled={itemPrice <= 0}
              onClick={handleScanNow}
            />
          </div>
        </div>
      </div>
    </div>
  );
}
