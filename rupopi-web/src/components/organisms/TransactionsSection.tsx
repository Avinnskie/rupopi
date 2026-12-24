"use client";

import React, { useMemo, useState } from "react";
import { ChevronRight, ReceiptText, Search, Trash2, X } from "lucide-react";

import {
  getCategoryById,
  TX_TYPE_LABELS,
  type TransactionModel,
  type WalletModel,
} from "@/data";
import { CategoryIcon, GlassSurface, PillButton, StatusBadge } from "@/components/atoms";
import { TransactionRow } from "@/components/molecules";
import {
  dateGroupHeader,
  formatCompactRupiah,
  formatRupiah,
  shortDate,
} from "@/lib/formatters";

type TxFilterKey = "all" | "expense" | "income" | "savings" | "receipt";

interface TransactionsSectionProps {
  transactions: TransactionModel[];
  walletsById: Record<string, WalletModel>;
  compactHomeMode?: boolean;
  onSeeAllTap?: () => void;
  onDeleteTransaction: (txId: string) => Promise<void>;
}

const FILTER_CHIPS: { key: TxFilterKey; label: string }[] = [
  { key: "all", label: "Semua" },
  { key: "expense", label: "Pengeluaran" },
  { key: "income", label: "Pemasukan" },
  { key: "savings", label: "Tabungan" },
  { key: "receipt", label: "Scan OCR" },
];

export function TransactionsSection({
  transactions,
  walletsById,
  compactHomeMode = false,
  onSeeAllTap,
  onDeleteTransaction,
}: TransactionsSectionProps) {
  const [filter, setFilter] = useState<TxFilterKey>("all");
  const [searchOpen, setSearchOpen] = useState(false);
  const [query, setQuery] = useState("");
  const [selectedTx, setSelectedTx] = useState<TransactionModel | null>(null);
  const [isDeleting, setIsDeleting] = useState(false);

  const visibleTransactions = useMemo(() => {
    if (compactHomeMode) {
      return transactions.slice(0, 4);
    }
    const q = query.trim().toLowerCase();
    return transactions.filter((tx) => {
      if (filter === "expense" && tx.type !== "expense") return false;
      if (filter === "income" && tx.type !== "income") return false;
      if (filter === "savings" && tx.type !== "savings") return false;
      if (filter === "receipt" && !tx.isFromReceipt) return false;
      if (q) {
        const hay = [
          tx.title,
          tx.merchant ?? "",
          tx.note ?? "",
          getCategoryById(tx.categoryId).label,
          walletsById[tx.walletId]?.name ?? "",
        ]
          .join(" ")
          .toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [compactHomeMode, filter, query, transactions, walletsById]);

  const grouped = useMemo(() => {
    const map = new Map<string, TransactionModel[]>();
    for (const tx of visibleTransactions) {
      const header = dateGroupHeader(tx.occurredAt);
      const list = map.get(header) ?? [];
      list.push(tx);
      map.set(header, list);
    }
    return Array.from(map.entries());
  }, [visibleTransactions]);

  const handleDelete = async (tx: TransactionModel) => {
    setIsDeleting(true);
    try {
      await onDeleteTransaction(tx.id);
      setSelectedTx(null);
    } finally {
      setIsDeleting(false);
    }
  };

  return (
    <>
      <GlassSurface className="p-4">
        <div className="flex items-center justify-between gap-2">
          <h2 className="text-[16px] font-extrabold tracking-[-0.02em] text-[#111315]">
            Transaksi
          </h2>
          {compactHomeMode ? (
            <button
              type="button"
              onClick={onSeeAllTap}
              className="inline-flex items-center gap-0.5 text-xs font-bold text-[#4B5563] hover:text-[#111315] cursor-pointer"
            >
              Lihat selengkapnya
              <ChevronRight className="w-3.5 h-3.5" />
            </button>
          ) : (
            <button
              type="button"
              onClick={() => {
                setSearchOpen((v) => !v);
                if (searchOpen) setQuery("");
              }}
              className="inline-flex items-center gap-1 text-xs font-bold text-[#4B5563] hover:text-[#111315] cursor-pointer"
            >
              {searchOpen ? (
                <>
                  <X className="w-3.5 h-3.5" /> Tutup
                </>
              ) : (
                <>
                  <Search className="w-3.5 h-3.5" /> Cari
                </>
              )}
            </button>
          )}
        </div>

        {!compactHomeMode && searchOpen && (
          <div className="mt-3 flex items-center gap-2 rounded-2xl bg-[#F1F3EE] px-3.5 py-2.5">
            <Search className="w-4 h-4 text-[#7B838F] shrink-0" />
            <input
              type="text"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Cari merchant, kategori, atau catatan..."
              className="w-full bg-transparent text-xs font-semibold text-[#111315] placeholder:text-[#7B838F] outline-none"
              autoFocus
            />
            {query && (
              <button
                type="button"
                onClick={() => setQuery("")}
                className="text-[#7B838F] hover:text-[#111315] cursor-pointer"
              >
                <X className="w-3.5 h-3.5" />
              </button>
            )}
          </div>
        )}

        {!compactHomeMode && (
          <div className="mt-3 flex items-center gap-2 overflow-x-auto no-scrollbar pb-1">
            {FILTER_CHIPS.map((c) => {
              const active = filter === c.key;
              return (
                <button
                  key={c.key}
                  type="button"
                  onClick={() => setFilter(c.key)}
                  className={[
                    "shrink-0 rounded-full px-3.5 py-1.5 text-xs font-bold transition-colors cursor-pointer",
                    active
                      ? "bg-[#D4F872] text-[#111315]"
                      : "bg-[#F1F3EE] text-[#4B5563] hover:text-[#111315]",
                  ].join(" ")}
                >
                  {c.label}
                </button>
              );
            })}
          </div>
        )}

        {visibleTransactions.length === 0 ? (
          <div className="py-10 text-center">
            <div className="w-11 h-11 mx-auto rounded-2xl bg-[#F1F3EE] text-[#7B838F] flex items-center justify-center">
              <ReceiptText className="w-5 h-5" />
            </div>
            <p className="mt-3 text-sm font-bold text-[#111315]">
              Belum ada transaksi
            </p>
            <p className="mt-1 text-xs text-[#7B838F]">
              Catat transaksi manual atau scan struk belanja dengan AI.
            </p>
          </div>
        ) : compactHomeMode ? (
          <div className="mt-2 divide-y divide-[#F1F3EE]">
            {visibleTransactions.map((tx) => (
              <TransactionRow
                key={tx.id}
                transaction={tx}
                wallet={walletsById[tx.walletId]}
                onClick={() => setSelectedTx(tx)}
              />
            ))}
          </div>
        ) : (
          <div className="mt-3 space-y-4">
            {grouped.map(([groupLabel, items]) => (
              <div key={groupLabel}>
                <p className="text-[11px] font-bold tracking-wider text-[#7B838F] mb-1">
                  {groupLabel}
                </p>
                <div className="divide-y divide-[#F1F3EE]">
                  {items.map((tx) => (
                    <TransactionRow
                      key={tx.id}
                      transaction={tx}
                      wallet={walletsById[tx.walletId]}
                      onClick={() => setSelectedTx(tx)}
                    />
                  ))}
                </div>
              </div>
            ))}
          </div>
        )}
      </GlassSurface>

      {/* Transaction Detail Sheet */}
      {selectedTx && (
        <div
          className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center p-0 sm:p-4"
          onClick={() => setSelectedTx(null)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="animate-slide-up w-full max-w-[460px] rounded-t-[28px] sm:rounded-[28px] bg-white p-5 pb-safe max-h-[85dvh] overflow-y-auto shadow-2xl"
          >
            <div className="w-10 h-1 rounded-full bg-[#E7EAE3] mx-auto mb-4 sm:hidden" />
            <div className="flex items-start justify-between gap-3">
              <div className="flex items-center gap-3 min-w-0">
                <CategoryIcon categoryId={selectedTx.categoryId} size="lg" />
                <div className="min-w-0">
                  <h3 className="text-base font-extrabold text-[#111315] truncate">
                    {selectedTx.title}
                  </h3>
                  <p className="text-xs font-medium text-[#7B838F]">
                    {getCategoryById(selectedTx.categoryId).label} -{" "}
                    {TX_TYPE_LABELS[selectedTx.type]}
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setSelectedTx(null)}
                className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            <div className="mt-5 rounded-2xl bg-[#F5F6F2] p-4 text-center">
              <p className="text-xs font-semibold text-[#7B838F]">Nominal</p>
              <p
                className={[
                  "mt-1 text-[28px] font-extrabold tracking-[-0.03em] tabular-nums-rupopi",
                  selectedTx.type === "income"
                    ? "text-[#15803D]"
                    : "text-[#111315]",
                ].join(" ")}
              >
                {formatRupiah(selectedTx.amount, {
                  withSign: true,
                  isPositive: selectedTx.type === "income",
                })}
              </p>
              {selectedTx.discountAmount > 0 && (
                <div className="mt-2 inline-flex">
                  <StatusBadge
                    label={`Hemat voucher ${formatRupiah(selectedTx.discountAmount)}`}
                    tone="positive"
                  />
                </div>
              )}
            </div>

            <div className="mt-4 rounded-2xl border border-[#E7EAE3] divide-y divide-[#F1F3EE] text-xs">
              <div className="flex items-center justify-between px-3.5 py-2.5">
                <span className="text-[#7B838F] font-semibold">Dompet</span>
                <span className="font-bold text-[#111315]">
                  {walletsById[selectedTx.walletId]?.name ?? "-"}
                </span>
              </div>
              <div className="flex items-center justify-between px-3.5 py-2.5">
                <span className="text-[#7B838F] font-semibold">Tanggal</span>
                <span className="font-bold text-[#111315]">
                  {shortDate(selectedTx.occurredAt)}
                </span>
              </div>
              {selectedTx.merchant && (
                <div className="flex items-center justify-between px-3.5 py-2.5">
                  <span className="text-[#7B838F] font-semibold">Merchant</span>
                  <span className="font-bold text-[#111315] truncate max-w-[200px]">
                    {selectedTx.merchant}
                  </span>
                </div>
              )}
              {selectedTx.note && (
                <div className="px-3.5 py-2.5">
                  <span className="text-[#7B838F] font-semibold block mb-1">
                    Catatan
                  </span>
                  <p className="font-semibold text-[#111315] leading-relaxed">
                    {selectedTx.note}
                  </p>
                </div>
              )}
            </div>

            {selectedTx.receiptItems.length > 0 && (
              <div className="mt-4">
                <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F] mb-2">
                  Rincian Item Struk ({selectedTx.receiptItems.length})
                </p>
                <div className="rounded-2xl border border-[#E7EAE3] divide-y divide-[#F1F3EE] text-xs">
                  {selectedTx.receiptItems.map((item, idx) => (
                    <div
                      key={`${item.name}-${idx}`}
                      className="flex items-center justify-between gap-2 px-3.5 py-2.5"
                    >
                      <span className="font-semibold text-[#111315] truncate">
                        {item.quantity}x {item.name}
                      </span>
                      <span className="font-bold text-[#111315] tabular-nums-rupopi shrink-0">
                        {formatCompactRupiah(item.price)}
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            )}

            <div className="mt-5">
              <PillButton
                label="Hapus Transaksi"
                icon={<Trash2 className="w-4 h-4" />}
                variant="danger"
                expand
                isLoading={isDeleting}
                onClick={() => handleDelete(selectedTx)}
              />
            </div>
          </div>
        </div>
      )}
    </>
  );
}
