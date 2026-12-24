"use client";

import React, { useMemo, useState } from "react";
import { Check, Delete, X } from "lucide-react";

import {
  EXPENSE_CATEGORIES,
  INCOME_CATEGORIES,
  WALLET_THEME_STYLES,
  type TransactionType,
  type WalletModel,
} from "@/data";
import { AppInput, CurrencyInput, PillButton, renderCategoryGlyph } from "@/components/atoms";
import { evaluateCalculatorExpression } from "@/lib/calculatorMath";
import {
  formatCalculatorExpression,
  formatPlainNumber,
  formatRupiah,
  parseRupiahInput,
} from "@/lib/formatters";

interface TransactionCalculatorModalProps {
  initialType: "expense" | "income" | "transfer";
  wallets: WalletModel[];
  onClose: () => void;
  onSave: (payload: {
    walletId: string;
    destinationWalletId?: string | null;
    title: string;
    categoryId: string;
    type: TransactionType;
    amount: number;
    discountAmount: number;
    note: string;
    occurredAt: string;
  }) => Promise<void>;
}

const KEYPAD_ROWS = [
  ["7", "8", "9", "÷"],
  ["4", "5", "6", "×"],
  ["1", "2", "3", "-"],
  ["C", "0", "000", "+"],
];

export function TransactionCalculatorModal({
  initialType,
  wallets,
  onClose,
  onSave,
}: TransactionCalculatorModalProps) {
  const [txType, setTxType] = useState<"expense" | "income" | "transfer">(
    initialType
  );
  const [expression, setExpression] = useState("");
  const [title, setTitle] = useState("");
  const [discountText, setDiscountText] = useState("");
  const [note, setNote] = useState("");
  const [categoryId, setCategoryId] = useState(
    initialType === "income" ? "salary" : "food"
  );
  const [walletId, setWalletId] = useState(
    wallets.find((w) => w.isActive && !w.isFrozen)?.id ?? wallets[0]?.id ?? ""
  );
  const [destWalletId, setDestWalletId] = useState(
    wallets.find((w) => w.id !== wallets[0]?.id)?.id ?? wallets[0]?.id ?? ""
  );
  const [isSaving, setIsSaving] = useState(false);

  const amount = useMemo(
    () => evaluateCalculatorExpression(expression),
    [expression]
  );

  const categories =
    txType === "income"
      ? INCOME_CATEGORIES
      : EXPENSE_CATEGORIES.filter((c) => c.id !== "savings_out");

  const handleTypeChange = (next: "expense" | "income" | "transfer") => {
    setTxType(next);
    if (next === "income") setCategoryId("salary");
    else if (next === "expense") setCategoryId("food");
  };

  const handleKeyPress = (key: string) => {
    if (key === "C") {
      setExpression("");
      return;
    }
    if (["+", "-", "×", "÷"].includes(key)) {
      if (!expression) return;
      const last = expression[expression.length - 1];
      if (["+", "-", "×", "÷"].includes(last)) {
        setExpression((prev) => prev.slice(0, -1) + key);
      } else {
        setExpression((prev) => prev + key);
      }
      return;
    }
    setExpression((prev) => (prev.length >= 18 ? prev : prev + key));
  };

  const handleBackspace = () => {
    setExpression((prev) => prev.slice(0, -1));
  };

  const handleEvaluateInline = () => {
    if (amount > 0) {
      setExpression(String(amount));
    }
  };

  const handleSubmit = async () => {
    if (amount <= 0 || !walletId) return;
    if (txType === "transfer" && (!destWalletId || destWalletId === walletId)) {
      return;
    }

    const activeCat = categories.find((c) => c.id === categoryId);
    const defaultTitle =
      txType === "transfer"
        ? `Transfer ke ${wallets.find((w) => w.id === destWalletId)?.name ?? "Dompet"}`
        : activeCat?.label ?? "Transaksi";

    setIsSaving(true);
    try {
      await onSave({
        walletId,
        destinationWalletId: txType === "transfer" ? destWalletId : null,
        title: title.trim() || defaultTitle,
        categoryId: txType === "transfer" ? "other_expense" : categoryId,
        type: txType,
        amount,
        discountAmount: txType === "expense" ? parseRupiahInput(discountText) : 0,
        note: note.trim(),
        occurredAt: new Date().toISOString(),
      });
      onClose();
    } finally {
      setIsSaving(false);
    }
  };

  return (
    <div
      className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center"
      onClick={onClose}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className="animate-slide-up w-full max-w-[460px] rounded-t-[30px] sm:rounded-[30px] bg-white max-h-[92dvh] flex flex-col overflow-hidden shadow-2xl"
      >
        <div className="px-5 pt-4 pb-3 border-b border-[#F1F3EE] flex items-center justify-between">
          <h2 className="text-base font-extrabold text-[#111315]">
            Catat Transaksi
          </h2>
          <button
            type="button"
            onClick={onClose}
            aria-label="Tutup modal"
            className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
          >
            <X className="w-4 h-4" />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto px-5 py-4 space-y-4">
          {/* 3-way Type Switcher */}
          <div className="grid grid-cols-3 gap-1 rounded-full bg-[#F1F3EE] p-1">
            {(
              [
                { id: "expense", label: "Pengeluaran" },
                { id: "income", label: "Isi Saldo" },
                { id: "transfer", label: "Transfer" },
              ] as const
            ).map((tab) => (
              <button
                key={tab.id}
                type="button"
                onClick={() => handleTypeChange(tab.id)}
                className={[
                  "rounded-full py-2 text-xs font-extrabold transition-all cursor-pointer",
                  txType === tab.id
                    ? "bg-[#111315] text-white shadow-sm"
                    : "text-[#4B5563] hover:text-[#111315]",
                ].join(" ")}
              >
                {tab.label}
              </button>
            ))}
          </div>

          {/* Expression + Calculated Hero Amount */}
          <div className="rounded-2xl bg-[#F5F6F2] px-4 py-3.5 text-right">
            <div className="flex items-center justify-between text-xs font-semibold text-[#7B838F]">
              <span>Nominal</span>
              <span className="truncate max-w-[220px] tabular-nums-rupopi">
                {expression ? formatCalculatorExpression(expression) : "0"}
              </span>
            </div>
            <div className="mt-1 flex items-center justify-between gap-2">
              <button
                type="button"
                onClick={handleBackspace}
                aria-label="Hapus digit"
                className="w-9 h-9 rounded-xl bg-white border border-[#E7EAE3] flex items-center justify-center text-[#4B5563] active:scale-95 cursor-pointer"
              >
                <Delete className="w-4 h-4" />
              </button>
              <p className="text-[28px] font-extrabold tracking-[-0.03em] text-[#111315] tabular-nums-rupopi truncate">
                {formatRupiah(amount)}
              </p>
            </div>
          </div>

          {/* Compact Calculator Keypad */}
          <div className="grid grid-cols-4 gap-2">
            {KEYPAD_ROWS.flat().map((key) => {
              const isOp = ["+", "-", "×", "÷", "C"].includes(key);
              return (
                <button
                  key={key}
                  type="button"
                  onClick={() => handleKeyPress(key)}
                  className={[
                    "h-11 rounded-2xl text-sm font-extrabold transition-transform active:scale-95 cursor-pointer",
                    key === "C"
                      ? "bg-[#FEE2E2] text-[#DC2626]"
                      : isOp
                        ? "bg-[#E6DFFD] text-[#111315]"
                        : "bg-[#F1F3EE] text-[#111315] hover:bg-[#e7eae2]",
                  ].join(" ")}
                >
                  {key}
                </button>
              );
            })}
            <button
              type="button"
              onClick={handleEvaluateInline}
              className="col-span-4 h-9 rounded-xl bg-[#F8F9F6] border border-[#E7EAE3] text-xs font-bold text-[#4B5563] cursor-pointer"
            >
              Hitung (= {formatPlainNumber(amount)})
            </button>
          </div>

          {/* Source Wallet Pills */}
          <div>
            <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F] mb-2">
              {txType === "income"
                ? "Masuk ke Dompet"
                : txType === "transfer"
                  ? "Dari Dompet"
                  : "Bayar Dari"}
            </p>
            <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pb-1">
              {wallets.map((w) => {
                const active = w.id === walletId;
                return (
                  <button
                    key={w.id}
                    type="button"
                    disabled={w.isFrozen}
                    onClick={() => setWalletId(w.id)}
                    className={[
                      "shrink-0 inline-flex items-center gap-2 rounded-full px-3.5 py-2 text-xs font-bold border cursor-pointer disabled:opacity-40",
                      active
                        ? "bg-[#111315] text-white border-[#111315]"
                        : "bg-white text-[#111315] border-[#E7EAE3]",
                    ].join(" ")}
                  >
                    <span
                      className="w-2.5 h-2.5 rounded-full"
                      style={{
                        backgroundColor: WALLET_THEME_STYLES[w.themeKey].accent,
                      }}
                    />
                    {w.name}
                  </button>
                );
              })}
            </div>
          </div>

          {/* Destination Wallet (Transfer Only) */}
          {txType === "transfer" && (
            <div>
              <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F] mb-2">
                Tujuan Dompet
              </p>
              <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pb-1">
                {wallets
                  .filter((w) => w.id !== walletId)
                  .map((w) => {
                    const active = w.id === destWalletId;
                    return (
                      <button
                        key={w.id}
                        type="button"
                        onClick={() => setDestWalletId(w.id)}
                        className={[
                          "shrink-0 inline-flex items-center gap-2 rounded-full px-3.5 py-2 text-xs font-bold border cursor-pointer",
                          active
                            ? "bg-[#111315] text-white border-[#111315]"
                            : "bg-white text-[#111315] border-[#E7EAE3]",
                        ].join(" ")}
                      >
                        <span
                          className="w-2.5 h-2.5 rounded-full"
                          style={{
                            backgroundColor:
                              WALLET_THEME_STYLES[w.themeKey].accent,
                          }}
                        />
                        {w.name}
                      </button>
                    );
                  })}
              </div>
            </div>
          )}

          {/* Category Pills (Expense & Income) */}
          {txType !== "transfer" && (
            <div>
              <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F] mb-2">
                Kategori
              </p>
              <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pb-1">
                {categories.map((cat) => {
                  const active = cat.id === categoryId;
                  return (
                    <button
                      key={cat.id}
                      type="button"
                      onClick={() => setCategoryId(cat.id)}
                      className={[
                        "shrink-0 inline-flex items-center gap-1.5 rounded-full px-3 py-1.5 text-xs font-bold border cursor-pointer",
                        active
                          ? "bg-[#111315] text-white border-[#111315]"
                          : "bg-white text-[#111315] border-[#E7EAE3]",
                      ].join(" ")}
                    >
                      <span
                        style={{ color: active ? "#D4F872" : cat.color }}
                        className="flex items-center"
                      >
                        {renderCategoryGlyph(cat.iconKey, "w-3.5 h-3.5")}
                      </span>
                      {cat.label}
                    </button>
                  );
                })}
              </div>
            </div>
          )}

          <div className="grid grid-cols-1 gap-3">
            <AppInput
              label="Judul / Merchant (opsional)"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              placeholder={
                txType === "income"
                  ? "Contoh: Gaji bulanan"
                  : txType === "transfer"
                    ? "Contoh: Pindah ke E-Wallet"
                    : "Contoh: Kopi Kenangan"
              }
            />
            {txType === "expense" && (
              <CurrencyInput
                label="Hemat Voucher / Diskon (opsional)"
                value={discountText}
                onChange={setDiscountText}
                placeholder="0"
              />
            )}
            <AppInput
              label="Catatan (opsional)"
              value={note}
              onChange={(e) => setNote(e.target.value)}
              placeholder="Tambahkan detail singkat"
            />
          </div>
        </div>

        <div className="px-5 pt-3 pb-safe border-t border-[#F1F3EE] bg-white">
          <div className="pb-2">
            <PillButton
              label={
                txType === "income"
                  ? "Simpan Pemasukan"
                  : txType === "transfer"
                    ? "Kirim Transfer"
                    : "Simpan Pengeluaran"
              }
              icon={<Check className="w-4 h-4" />}
              variant="lime"
              expand
              isLoading={isSaving}
              disabled={
                amount <= 0 ||
                !walletId ||
                (txType === "transfer" &&
                  (!destWalletId || destWalletId === walletId))
              }
              onClick={handleSubmit}
            />
          </div>
        </div>
      </div>
    </div>
  );
}
