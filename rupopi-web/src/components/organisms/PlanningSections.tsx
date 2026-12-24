"use client";

import React, { useState } from "react";
import {
  Check,
  CheckCircle2,
  Handshake,
  PieChart,
  PiggyBank,
  Plus,
  Receipt,
  ScanLine,
  Trash2,
  X,
} from "lucide-react";

import {
  ENTRUSTED_PURPOSE_LABELS,
  EXPENSE_CATEGORIES,
  getCategoryById,
  WALLET_THEME_STYLES,
  type BillDebtKind,
  type BillDebtModel,
  type BudgetModel,
  type EntrustedFundModel,
  type EntrustedPurpose,
  type PlannedPurchaseModel,
  type SavingsGoalModel,
  type ScannerPrefillDraft,
  type WalletModel,
} from "@/data";
import {
  AppInput,
  CategoryIcon,
  CurrencyInput,
  GlassSurface,
  PillButton,
  StatusBadge,
} from "@/components/atoms";
import {
  formatCompactRupiah,
  formatPlainNumber,
  formatRupiah,
  parseRupiahInput,
  shortDate,
} from "@/lib/formatters";

export type PlanningTabKey = "savings" | "budget" | "bills" | "entrusted";

interface PlanningSectionsProps {
  activeSubTab: PlanningTabKey;
  wallets: WalletModel[];
  walletsById: Record<string, WalletModel>;
  savingsGoals: SavingsGoalModel[];
  budgets: BudgetModel[];
  spendByCategory: Record<string, number>;
  billsDebts: BillDebtModel[];
  entrustedFunds: EntrustedFundModel[];
  plannedPurchases: PlannedPurchaseModel[];
  onAddSavingsGoal: (params: {
    title: string;
    targetAmount: number;
    currentAmount?: number;
    deadline?: string | null;
    colorHex: string;
    iconKey: string;
    note?: string | null;
  }) => Promise<void>;
  onContributeGoal: (params: {
    goalId: string;
    walletId: string;
    amount: number;
    note?: string | null;
  }) => Promise<void>;
  onDeleteGoal: (goalId: string) => Promise<void>;
  onUpsertBudget: (params: {
    categoryId: string;
    limitAmount: number;
  }) => Promise<void>;
  onDeleteBudget: (budgetId: string) => Promise<void>;
  onAddBillDebt: (params: {
    kind: BillDebtKind;
    title: string;
    counterparty: string;
    categoryId: string;
    amount: number;
    dueDate: string;
    isRecurring?: boolean;
    note?: string | null;
  }) => Promise<void>;
  onPayBillDebt: (params: {
    itemId: string;
    walletId: string;
    payAmount: number;
  }) => Promise<void>;
  onDeleteBillDebt: (id: string) => Promise<void>;
  onAddEntrusted: (params: {
    walletId: string;
    title: string;
    ownerName: string;
    purpose: EntrustedPurpose;
    amount: number;
    note?: string | null;
    alsoCreditWallet: boolean;
  }) => Promise<void>;
  onReleaseEntrusted: (params: {
    fundId: string;
    releaseAmount: number;
    alsoDebitWallet: boolean;
  }) => Promise<void>;
  onDeleteEntrusted: (id: string) => Promise<void>;
  onScanPlannedPurchase: (draft: ScannerPrefillDraft) => void;
  onCancelPlannedPurchase: (id: string) => Promise<void>;
}

const GOAL_COLORS = ["#15803D", "#1D6FE0", "#7C3AED", "#D97706", "#EC4899"];

export function PlanningSections({
  activeSubTab,
  wallets,
  walletsById,
  savingsGoals,
  budgets,
  spendByCategory,
  billsDebts,
  entrustedFunds,
  plannedPurchases,
  onAddSavingsGoal,
  onContributeGoal,
  onDeleteGoal,
  onUpsertBudget,
  onDeleteBudget,
  onAddBillDebt,
  onPayBillDebt,
  onDeleteBillDebt,
  onAddEntrusted,
  onReleaseEntrusted,
  onDeleteEntrusted,
  onScanPlannedPurchase,
  onCancelPlannedPurchase,
}: PlanningSectionsProps) {
  const defaultWalletId =
    wallets.find((w) => w.isActive && !w.isFrozen)?.id ?? wallets[0]?.id ?? "";

  // Modals state
  const [modalMode, setModalMode] = useState<
    | null
    | "addGoal"
    | "topupGoal"
    | "addBudget"
    | "addBill"
    | "payBill"
    | "addEntrusted"
    | "releaseEntrusted"
  >(null);

  // Shared form states
  const [selectedGoal, setSelectedGoal] = useState<SavingsGoalModel | null>(null);
  const [selectedBill, setSelectedBill] = useState<BillDebtModel | null>(null);
  const [selectedFund, setSelectedFund] = useState<EntrustedFundModel | null>(null);

  const [title, setTitle] = useState("");
  const [subtitleInput, setSubtitleInput] = useState("");
  const [amountText, setAmountText] = useState("");
  const [secondaryAmountText, setSecondaryAmountText] = useState("");
  const [dateInput, setDateInput] = useState(
    () => new Date(Date.now() + 7 * 86400_000).toISOString().slice(0, 10)
  );
  const [walletId, setWalletId] = useState(defaultWalletId);
  const [categoryId, setCategoryId] = useState("food");
  const [goalColor, setGoalColor] = useState(GOAL_COLORS[0]);
  const [billKind, setBillKind] = useState<BillDebtKind>("bill");
  const [purpose, setPurpose] = useState<EntrustedPurpose>("sharedBill");
  const [adjustWalletFlag, setAdjustWalletFlag] = useState(true);
  const [isSaving, setIsSaving] = useState(false);

  const resetForms = () => {
    setTitle("");
    setSubtitleInput("");
    setAmountText("");
    setSecondaryAmountText("");
    setWalletId(defaultWalletId);
    setAdjustWalletFlag(true);
    setModalMode(null);
  };

  return (
    <div className="space-y-4">
      {/* SUBTAB 1: TABUNGAN & RENCANA BELANJA */}
      {activeSubTab === "savings" && (
        <>
          <div className="flex items-center justify-between gap-2">
            <h2 className="text-[15px] font-extrabold text-[#111315]">
              Target Tabungan ({savingsGoals.length})
            </h2>
            <PillButton
              label="Tambah Target"
              icon={<Plus className="w-3.5 h-3.5" />}
              variant="darkSolid"
              compact
              onClick={() => {
                resetForms();
                setModalMode("addGoal");
              }}
            />
          </div>

          {savingsGoals.length === 0 ? (
            <GlassSurface className="p-8 text-center">
              <PiggyBank className="w-8 h-8 text-[#7B838F] mx-auto" />
              <p className="mt-2.5 text-sm font-bold text-[#111315]">
                Belum ada target tabungan
              </p>
              <p className="mt-1 text-xs text-[#7B838F]">
                Buat target dana darurat, liburan, atau gadget impianmu.
              </p>
            </GlassSurface>
          ) : (
            <div className="space-y-3">
              {savingsGoals.map((g) => {
                const pct = Math.min(
                  100,
                  Math.round(
                    (g.currentAmount / Math.max(1, g.targetAmount)) * 100
                  )
                );
                return (
                  <GlassSurface key={g.id} className="p-4">
                    <div className="flex items-start justify-between gap-3">
                      <div className="min-w-0">
                        <div className="flex items-center gap-2">
                          <span
                            className="w-3 h-3 rounded-full shrink-0"
                            style={{ backgroundColor: g.colorHex }}
                          />
                          <p className="text-[14.5px] font-extrabold text-[#111315] truncate">
                            {g.title}
                          </p>
                        </div>
                        <p className="mt-0.5 text-xs font-medium text-[#7B838F]">
                          {g.deadline
                            ? `Target ${shortDate(g.deadline)}`
                            : "Tanpa batas waktu"}
                        </p>
                      </div>
                      <div className="flex items-center gap-1.5 shrink-0">
                        <StatusBadge
                          label={`${pct}%`}
                          tone={pct >= 100 ? "positive" : "info"}
                        />
                        <button
                          type="button"
                          onClick={() => onDeleteGoal(g.id)}
                          aria-label={`Hapus ${g.title}`}
                          className="p-1.5 rounded-full text-[#7B838F] hover:text-[#DC2626] cursor-pointer"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    </div>

                    <div className="mt-3 flex items-baseline justify-between gap-2 text-xs">
                      <span className="text-base font-extrabold text-[#111315] tabular-nums-rupopi">
                        {formatRupiah(g.currentAmount)}
                      </span>
                      <span className="font-semibold text-[#7B838F] tabular-nums-rupopi">
                        dari {formatRupiah(g.targetAmount)}
                      </span>
                    </div>

                    <div className="mt-2 h-2.5 w-full rounded-full bg-[#F1F3EE] overflow-hidden">
                      <div
                        className="h-full rounded-full transition-all duration-500"
                        style={{
                          width: `${pct}%`,
                          backgroundColor: g.colorHex,
                        }}
                      />
                    </div>

                    <div className="mt-3.5">
                      <PillButton
                        label="Setor Tabungan"
                        icon={<Plus className="w-3.5 h-3.5" />}
                        variant="lime"
                        compact
                        expand
                        onClick={() => {
                          resetForms();
                          setSelectedGoal(g);
                          setModalMode("topupGoal");
                        }}
                      />
                    </div>
                  </GlassSurface>
                );
              })}
            </div>
          )}

          {/* Saved Planned Purchases from Coba Dulu */}
          {plannedPurchases.length > 0 && (
            <div className="pt-2 space-y-2.5">
              <h3 className="text-xs font-extrabold uppercase tracking-wider text-[#7B838F]">
                Rencana Belanja (Coba Dulu)
              </h3>
              {plannedPurchases.map((item) => (
                <GlassSurface
                  key={item.id}
                  className="p-3.5 flex items-center justify-between gap-3"
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <CategoryIcon categoryId={item.categoryId} size="sm" />
                    <div className="min-w-0">
                      <p className="text-xs font-extrabold text-[#111315] truncate">
                        {item.title}
                      </p>
                      <p className="text-[11px] font-medium text-[#7B838F]">
                        {formatRupiah(item.price)} - Tinjau{" "}
                        {shortDate(item.reviewDate)}
                      </p>
                    </div>
                  </div>
                  <div className="flex items-center gap-1.5 shrink-0">
                    <button
                      type="button"
                      onClick={() =>
                        onScanPlannedPurchase({
                          title: item.title,
                          categoryId: item.categoryId,
                          expectedPrice: item.alternativePrice ?? item.price,
                          plannedPurchaseId: item.id,
                        })
                      }
                      className="inline-flex items-center gap-1 rounded-full bg-[#D4F872] px-3 py-1.5 text-[11px] font-extrabold text-[#111315] cursor-pointer"
                    >
                      <ScanLine className="w-3.5 h-3.5" /> Scan
                    </button>
                    <button
                      type="button"
                      onClick={() => onCancelPlannedPurchase(item.id)}
                      aria-label={`Hapus rencana ${item.title}`}
                      className="p-1.5 rounded-full text-[#7B838F] hover:text-[#DC2626] cursor-pointer"
                    >
                      <Trash2 className="w-4 h-4" />
                    </button>
                  </div>
                </GlassSurface>
              ))}
            </div>
          )}
        </>
      )}

      {/* SUBTAB 2: BUDGET */}
      {activeSubTab === "budget" && (
        <>
          <div className="flex items-center justify-between gap-2">
            <h2 className="text-[15px] font-extrabold text-[#111315]">
              Budget Bulan Ini ({budgets.length})
            </h2>
            <PillButton
              label="Atur Budget"
              icon={<Plus className="w-3.5 h-3.5" />}
              variant="darkSolid"
              compact
              onClick={() => {
                resetForms();
                setCategoryId("food");
                setModalMode("addBudget");
              }}
            />
          </div>

          {budgets.length === 0 ? (
            <GlassSurface className="p-8 text-center">
              <PieChart className="w-8 h-8 text-[#7B838F] mx-auto" />
              <p className="mt-2.5 text-sm font-bold text-[#111315]">
                Belum ada patokan budget
              </p>
              <p className="mt-1 text-xs text-[#7B838F]">
                Tetapkan batas belanja per kategori agar Sisa Aman lebih akurat.
              </p>
            </GlassSurface>
          ) : (
            <div className="space-y-3">
              {budgets.map((b) => {
                const cat = getCategoryById(b.categoryId);
                const spent = spendByCategory[b.categoryId] ?? 0;
                const pct = Math.round(
                  (spent / Math.max(1, b.limitAmount)) * 100
                );
                const over = spent > b.limitAmount;
                return (
                  <GlassSurface key={b.id} className="p-4">
                    <div className="flex items-center justify-between gap-2">
                      <div className="flex items-center gap-2.5 min-w-0">
                        <CategoryIcon categoryId={b.categoryId} size="sm" />
                        <div className="min-w-0">
                          <p className="text-sm font-extrabold text-[#111315] truncate">
                            {cat.label}
                          </p>
                          <p className="text-[11px] font-semibold text-[#7B838F]">
                            {over
                              ? `Melebihi ${formatCompactRupiah(spent - b.limitAmount)}`
                              : `Sisa ${formatCompactRupiah(b.limitAmount - spent)}`}
                          </p>
                        </div>
                      </div>
                      <div className="flex items-center gap-1.5 shrink-0">
                        <StatusBadge
                          label={`${pct}%`}
                          tone={
                            pct >= 100
                              ? "danger"
                              : pct >= 80
                                ? "warning"
                                : "positive"
                          }
                        />
                        <button
                          type="button"
                          onClick={() => onDeleteBudget(b.id)}
                          aria-label={`Hapus budget ${cat.label}`}
                          className="p-1.5 rounded-full text-[#7B838F] hover:text-[#DC2626] cursor-pointer"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    </div>

                    <div className="mt-3 flex items-center justify-between text-xs font-bold tabular-nums-rupopi">
                      <span className="text-[#111315]">
                        {formatRupiah(spent)}
                      </span>
                      <span className="text-[#7B838F]">
                        / {formatRupiah(b.limitAmount)}
                      </span>
                    </div>
                    <div className="mt-1.5 h-2.5 w-full rounded-full bg-[#F1F3EE] overflow-hidden">
                      <div
                        className="h-full rounded-full transition-all duration-500"
                        style={{
                          width: `${Math.min(100, pct)}%`,
                          backgroundColor:
                            pct >= 100
                              ? "#DC2626"
                              : pct >= 80
                                ? "#D97706"
                                : "#15803D",
                        }}
                      />
                    </div>
                  </GlassSurface>
                );
              })}
            </div>
          )}
        </>
      )}

      {/* SUBTAB 3: TAGIHAN & HUTANG */}
      {activeSubTab === "bills" && (
        <>
          <div className="flex items-center justify-between gap-2">
            <h2 className="text-[15px] font-extrabold text-[#111315]">
              Tagihan & Hutang ({billsDebts.length})
            </h2>
            <PillButton
              label="Tambah Tagihan"
              icon={<Plus className="w-3.5 h-3.5" />}
              variant="darkSolid"
              compact
              onClick={() => {
                resetForms();
                setBillKind("bill");
                setModalMode("addBill");
              }}
            />
          </div>

          {billsDebts.length === 0 ? (
            <GlassSurface className="p-8 text-center">
              <Receipt className="w-8 h-8 text-[#7B838F] mx-auto" />
              <p className="mt-2.5 text-sm font-bold text-[#111315]">
                Belum ada tagihan tercatat
              </p>
              <p className="mt-1 text-xs text-[#7B838F]">
                Catat kos, listrik, internet, atau cicilan agar tidak terlewat.
              </p>
            </GlassSurface>
          ) : (
            <div className="space-y-3">
              {billsDebts.map((b) => {
                const rem = Math.max(0, b.amount - b.paidAmount);
                const paid = b.status === "paid";
                return (
                  <GlassSurface key={b.id} className="p-4">
                    <div className="flex items-start justify-between gap-2">
                      <div className="min-w-0">
                        <p className="text-sm font-extrabold text-[#111315] truncate">
                          {b.title}
                        </p>
                        <p className="text-xs font-medium text-[#7B838F] truncate">
                          {b.counterparty} - Jatuh tempo {shortDate(b.dueDate)}
                        </p>
                      </div>
                      <div className="flex items-center gap-1.5 shrink-0">
                        <StatusBadge
                          label={
                            paid
                              ? "Lunas"
                              : b.kind === "receivable"
                                ? "Piutang"
                                : b.kind === "debt"
                                  ? "Hutang"
                                  : "Tagihan"
                          }
                          tone={paid ? "positive" : "warning"}
                        />
                        <button
                          type="button"
                          onClick={() => onDeleteBillDebt(b.id)}
                          aria-label={`Hapus ${b.title}`}
                          className="p-1.5 rounded-full text-[#7B838F] hover:text-[#DC2626] cursor-pointer"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    </div>

                    <div className="mt-3 flex items-center justify-between gap-3">
                      <div>
                        <p className="text-[11px] font-semibold text-[#7B838F]">
                          {paid ? "Total terbayar" : "Sisa kewajiban"}
                        </p>
                        <p className="text-base font-extrabold text-[#111315] tabular-nums-rupopi">
                          {formatRupiah(paid ? b.amount : rem)}
                        </p>
                      </div>
                      {!paid ? (
                        <PillButton
                          label={b.kind === "receivable" ? "Terima" : "Bayar"}
                          variant="lime"
                          compact
                          onClick={() => {
                            resetForms();
                            setSelectedBill(b);
                            setAmountText(formatPlainNumber(rem));
                            setModalMode("payBill");
                          }}
                        />
                      ) : (
                        <span className="inline-flex items-center gap-1 text-xs font-bold text-[#15803D]">
                          <CheckCircle2 className="w-4 h-4" /> Selesai
                        </span>
                      )}
                    </div>
                  </GlassSurface>
                );
              })}
            </div>
          )}
        </>
      )}

      {/* SUBTAB 4: UANG TITIPAN */}
      {activeSubTab === "entrusted" && (
        <>
          <div className="flex items-center justify-between gap-2">
            <h2 className="text-[15px] font-extrabold text-[#111315]">
              Uang Titipan ({entrustedFunds.length})
            </h2>
            <PillButton
              label="Catat Titipan"
              icon={<Plus className="w-3.5 h-3.5" />}
              variant="darkSolid"
              compact
              onClick={() => {
                resetForms();
                setModalMode("addEntrusted");
              }}
            />
          </div>

          <div className="rounded-2xl bg-[#E6DFFD]/65 px-4 py-3 text-xs text-[#111315] leading-relaxed">
            <strong>Apa itu Uang Titipan?</strong> Saldo titipan tetap tampil di
            rekening, namun otomatis dikecualikan dari perhitungan{" "}
            <strong>Sisa Aman</strong> agar tidak terpakai tanpa sengaja.
          </div>

          {entrustedFunds.length === 0 ? (
            <GlassSurface className="p-8 text-center">
              <Handshake className="w-8 h-8 text-[#7B838F] mx-auto" />
              <p className="mt-2.5 text-sm font-bold text-[#111315]">
                Tidak ada dana titipan aktif
              </p>
              <p className="mt-1 text-xs text-[#7B838F]">
                Tandai patungan kos, uang kas, atau titipan keluarga di sini.
              </p>
            </GlassSurface>
          ) : (
            <div className="space-y-3">
              {entrustedFunds.map((f) => {
                const rem = Math.max(0, f.amount - f.releasedAmount);
                return (
                  <GlassSurface key={f.id} className="p-4">
                    <div className="flex items-start justify-between gap-2">
                      <div className="min-w-0">
                        <p className="text-sm font-extrabold text-[#111315] truncate">
                          {f.title}
                        </p>
                        <p className="text-xs font-medium text-[#7B838F] truncate">
                          Dari {f.ownerName} -{" "}
                          {ENTRUSTED_PURPOSE_LABELS[f.purpose]}
                        </p>
                        <p className="text-[11px] font-medium text-[#7B838F] mt-0.5">
                          Dompet: {walletsById[f.walletId]?.name ?? "-"}
                        </p>
                      </div>
                      <div className="flex items-center gap-1.5 shrink-0">
                        <StatusBadge
                          label={f.isSettled ? "Selesai" : "Dititipkan"}
                          tone={f.isSettled ? "positive" : "info"}
                        />
                        <button
                          type="button"
                          onClick={() => onDeleteEntrusted(f.id)}
                          aria-label={`Hapus ${f.title}`}
                          className="p-1.5 rounded-full text-[#7B838F] hover:text-[#DC2626] cursor-pointer"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    </div>

                    <div className="mt-3 flex items-center justify-between gap-2">
                      <div>
                        <p className="text-[11px] font-semibold text-[#7B838F]">
                          {f.isSettled ? "Total titipan" : "Masih dipegang"}
                        </p>
                        <p className="text-base font-extrabold text-[#111315] tabular-nums-rupopi">
                          {formatRupiah(f.isSettled ? f.amount : rem)}
                        </p>
                      </div>
                      {!f.isSettled && (
                        <PillButton
                          label="Salurkan"
                          variant="lime"
                          compact
                          onClick={() => {
                            resetForms();
                            setSelectedFund(f);
                            setAmountText(formatPlainNumber(rem));
                            setModalMode("releaseEntrusted");
                          }}
                        />
                      )}
                    </div>
                  </GlassSurface>
                );
              })}
            </div>
          )}
        </>
      )}

      {/* UNIFIED ACTION MODALS */}
      {modalMode && (
        <div
          className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center"
          onClick={resetForms}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="animate-slide-up w-full max-w-[460px] rounded-t-[28px] sm:rounded-[28px] bg-white p-5 pb-safe max-h-[88dvh] overflow-y-auto shadow-2xl space-y-4"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-base font-extrabold text-[#111315]">
                {modalMode === "addGoal" && "Tambah Target Tabungan"}
                {modalMode === "topupGoal" &&
                  `Setor ke ${selectedGoal?.title ?? "Tabungan"}`}
                {modalMode === "addBudget" && "Atur Budget Bulanan"}
                {modalMode === "addBill" && "Tambah Tagihan / Hutang"}
                {modalMode === "payBill" &&
                  `Bayar ${selectedBill?.title ?? "Tagihan"}`}
                {modalMode === "addEntrusted" && "Catat Uang Titipan"}
                {modalMode === "releaseEntrusted" &&
                  `Salurkan ${selectedFund?.title ?? "Titipan"}`}
              </h3>
              <button
                type="button"
                onClick={resetForms}
                className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            {/* ADD GOAL */}
            {modalMode === "addGoal" && (
              <>
                <AppInput
                  label="Nama Target"
                  value={title}
                  onChange={(e) => setTitle(e.target.value)}
                  placeholder="Contoh: Dana Darurat, Liburan Bali"
                />
                <CurrencyInput
                  label="Target Nominal"
                  value={amountText}
                  onChange={setAmountText}
                  placeholder="5.000.000"
                />
                <CurrencyInput
                  label="Sudah Terkumpul (opsional)"
                  value={secondaryAmountText}
                  onChange={setSecondaryAmountText}
                  placeholder="0"
                />
                <AppInput
                  label="Target Tanggal (opsional)"
                  type="date"
                  value={dateInput}
                  onChange={(e) => setDateInput(e.target.value)}
                />
                <div className="flex items-center gap-2.5">
                  {GOAL_COLORS.map((hex) => (
                    <button
                      key={hex}
                      type="button"
                      onClick={() => setGoalColor(hex)}
                      className={[
                        "w-8 h-8 rounded-full cursor-pointer",
                        goalColor === hex
                          ? "ring-2 ring-[#111315] ring-offset-2"
                          : "",
                      ].join(" ")}
                      style={{ backgroundColor: hex }}
                    />
                  ))}
                </div>
                <PillButton
                  label="Simpan Target"
                  icon={<Check className="w-4 h-4" />}
                  variant="lime"
                  expand
                  isLoading={isSaving}
                  disabled={!title.trim() || parseRupiahInput(amountText) <= 0}
                  onClick={async () => {
                    setIsSaving(true);
                    try {
                      await onAddSavingsGoal({
                        title: title.trim(),
                        targetAmount: parseRupiahInput(amountText),
                        currentAmount: parseRupiahInput(secondaryAmountText),
                        deadline: dateInput
                          ? new Date(`${dateInput}T00:00:00`).toISOString()
                          : null,
                        colorHex: goalColor,
                        iconKey: "piggy-bank",
                      });
                      resetForms();
                    } finally {
                      setIsSaving(false);
                    }
                  }}
                />
              </>
            )}

            {/* TOPUP GOAL */}
            {modalMode === "topupGoal" && selectedGoal && (
              <>
                <CurrencyInput
                  label="Nominal Setoran"
                  value={amountText}
                  onChange={setAmountText}
                  placeholder="250.000"
                />
                <div>
                  <p className="text-xs font-semibold text-[#7B838F] mb-1.5">
                    Ambil dari Dompet
                  </p>
                  <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pb-1">
                    {wallets.map((w) => (
                      <button
                        key={w.id}
                        type="button"
                        onClick={() => setWalletId(w.id)}
                        className={[
                          "shrink-0 inline-flex items-center gap-1.5 rounded-full px-3.5 py-2 text-xs font-bold border cursor-pointer",
                          walletId === w.id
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
                    ))}
                  </div>
                </div>
                <PillButton
                  label="Konfirmasi Setoran"
                  icon={<Check className="w-4 h-4" />}
                  variant="lime"
                  expand
                  isLoading={isSaving}
                  disabled={!walletId || parseRupiahInput(amountText) <= 0}
                  onClick={async () => {
                    setIsSaving(true);
                    try {
                      await onContributeGoal({
                        goalId: selectedGoal.id,
                        walletId,
                        amount: parseRupiahInput(amountText),
                      });
                      resetForms();
                    } finally {
                      setIsSaving(false);
                    }
                  }}
                />
              </>
            )}

            {/* ADD / UPDATE BUDGET */}
            {modalMode === "addBudget" && (
              <>
                <div>
                  <p className="text-xs font-semibold text-[#7B838F] mb-1.5">
                    Pilih Kategori
                  </p>
                  <div className="flex flex-wrap gap-1.5">
                    {EXPENSE_CATEGORIES.filter((c) => c.id !== "savings_out").map(
                      (c) => (
                        <button
                          key={c.id}
                          type="button"
                          onClick={() => setCategoryId(c.id)}
                          className={[
                            "rounded-full px-3 py-1.5 text-xs font-bold border cursor-pointer",
                            categoryId === c.id
                              ? "bg-[#111315] text-white border-[#111315]"
                              : "bg-white text-[#4B5563] border-[#E7EAE3]",
                          ].join(" ")}
                        >
                          {c.label}
                        </button>
                      )
                    )}
                  </div>
                </div>
                <CurrencyInput
                  label="Batas Bulanan"
                  value={amountText}
                  onChange={setAmountText}
                  placeholder="1.500.000"
                />
                <PillButton
                  label="Simpan Budget"
                  icon={<Check className="w-4 h-4" />}
                  variant="lime"
                  expand
                  isLoading={isSaving}
                  disabled={parseRupiahInput(amountText) <= 0}
                  onClick={async () => {
                    setIsSaving(true);
                    try {
                      await onUpsertBudget({
                        categoryId,
                        limitAmount: parseRupiahInput(amountText),
                      });
                      resetForms();
                    } finally {
                      setIsSaving(false);
                    }
                  }}
                />
              </>
            )}

            {/* ADD BILL / DEBT */}
            {modalMode === "addBill" && (
              <>
                <div className="grid grid-cols-3 gap-2">
                  {(
                    [
                      { k: "bill", l: "Tagihan" },
                      { k: "debt", l: "Hutang" },
                      { k: "receivable", l: "Piutang" },
                    ] as const
                  ).map((o) => (
                    <button
                      key={o.k}
                      type="button"
                      onClick={() => setBillKind(o.k)}
                      className={[
                        "rounded-2xl py-2.5 text-xs font-bold cursor-pointer",
                        billKind === o.k
                          ? "bg-[#111315] text-white"
                          : "bg-[#F1F3EE] text-[#4B5563]",
                      ].join(" ")}
                    >
                      {o.l}
                    </button>
                  ))}
                </div>
                <AppInput
                  label="Judul Tagihan"
                  value={title}
                  onChange={(e) => setTitle(e.target.value)}
                  placeholder="Contoh: WiFi Indihome / Bayar Kos"
                />
                <AppInput
                  label="Pihak Terkait"
                  value={subtitleInput}
                  onChange={(e) => setSubtitleInput(e.target.value)}
                  placeholder="Contoh: Ibu Kos / Telkom"
                />
                <CurrencyInput
                  label="Nominal"
                  value={amountText}
                  onChange={setAmountText}
                  placeholder="350.000"
                />
                <AppInput
                  label="Jatuh Tempo"
                  type="date"
                  value={dateInput}
                  onChange={(e) => setDateInput(e.target.value)}
                />
                <PillButton
                  label="Simpan Tagihan"
                  icon={<Check className="w-4 h-4" />}
                  variant="lime"
                  expand
                  isLoading={isSaving}
                  disabled={!title.trim() || parseRupiahInput(amountText) <= 0}
                  onClick={async () => {
                    setIsSaving(true);
                    try {
                      await onAddBillDebt({
                        kind: billKind,
                        title: title.trim(),
                        counterparty: subtitleInput.trim() || "Pihak Terkait",
                        categoryId: "bills",
                        amount: parseRupiahInput(amountText),
                        dueDate: new Date(`${dateInput}T00:00:00`).toISOString(),
                      });
                      resetForms();
                    } finally {
                      setIsSaving(false);
                    }
                  }}
                />
              </>
            )}

            {/* PAY BILL */}
            {modalMode === "payBill" && selectedBill && (
              <>
                <CurrencyInput
                  label="Nominal Pembayaran"
                  value={amountText}
                  onChange={setAmountText}
                />
                <div>
                  <p className="text-xs font-semibold text-[#7B838F] mb-1.5">
                    Pilih Dompet
                  </p>
                  <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pb-1">
                    {wallets.map((w) => (
                      <button
                        key={w.id}
                        type="button"
                        onClick={() => setWalletId(w.id)}
                        className={[
                          "shrink-0 rounded-full px-3.5 py-2 text-xs font-bold border cursor-pointer",
                          walletId === w.id
                            ? "bg-[#111315] text-white border-[#111315]"
                            : "bg-white text-[#111315] border-[#E7EAE3]",
                        ].join(" ")}
                      >
                        {w.name}
                      </button>
                    ))}
                  </div>
                </div>
                <PillButton
                  label="Konfirmasi Pembayaran"
                  icon={<Check className="w-4 h-4" />}
                  variant="lime"
                  expand
                  isLoading={isSaving}
                  disabled={!walletId || parseRupiahInput(amountText) <= 0}
                  onClick={async () => {
                    setIsSaving(true);
                    try {
                      await onPayBillDebt({
                        itemId: selectedBill.id,
                        walletId,
                        payAmount: parseRupiahInput(amountText),
                      });
                      resetForms();
                    } finally {
                      setIsSaving(false);
                    }
                  }}
                />
              </>
            )}

            {/* ADD ENTRUSTED FUND */}
            {modalMode === "addEntrusted" && (
              <>
                <AppInput
                  label="Nama Titipan"
                  value={title}
                  onChange={(e) => setTitle(e.target.value)}
                  placeholder="Contoh: Patungan Bayar Kos"
                />
                <AppInput
                  label="Pemilik Dana"
                  value={subtitleInput}
                  onChange={(e) => setSubtitleInput(e.target.value)}
                  placeholder="Contoh: Raka / Ibu"
                />
                <CurrencyInput
                  label="Nominal Titipan"
                  value={amountText}
                  onChange={setAmountText}
                  placeholder="180.000"
                />
                <div>
                  <p className="text-xs font-semibold text-[#7B838F] mb-1.5">
                    Keperluan
                  </p>
                  <div className="flex flex-wrap gap-1.5">
                    {(Object.keys(ENTRUSTED_PURPOSE_LABELS) as EntrustedPurpose[]).map(
                      (p) => (
                        <button
                          key={p}
                          type="button"
                          onClick={() => setPurpose(p)}
                          className={[
                            "rounded-full px-3 py-1.5 text-xs font-bold border cursor-pointer",
                            purpose === p
                              ? "bg-[#111315] text-white border-[#111315]"
                              : "bg-white text-[#4B5563] border-[#E7EAE3]",
                          ].join(" ")}
                        >
                          {ENTRUSTED_PURPOSE_LABELS[p]}
                        </button>
                      )
                    )}
                  </div>
                </div>
                <div>
                  <p className="text-xs font-semibold text-[#7B838F] mb-1.5">
                    Tersimpan di Dompet
                  </p>
                  <div className="flex items-center gap-2 overflow-x-auto no-scrollbar pb-1">
                    {wallets.map((w) => (
                      <button
                        key={w.id}
                        type="button"
                        onClick={() => setWalletId(w.id)}
                        className={[
                          "shrink-0 rounded-full px-3.5 py-2 text-xs font-bold border cursor-pointer",
                          walletId === w.id
                            ? "bg-[#111315] text-white border-[#111315]"
                            : "bg-white text-[#111315] border-[#E7EAE3]",
                        ].join(" ")}
                      >
                        {w.name}
                      </button>
                    ))}
                  </div>
                </div>
                <label className="flex items-center gap-2.5 text-xs font-semibold text-[#111315] cursor-pointer">
                  <input
                    type="checkbox"
                    checked={adjustWalletFlag}
                    onChange={(e) => setAdjustWalletFlag(e.target.checked)}
                    className="w-4 h-4 accent-[#111315]"
                  />
                  Tambahkan nominal ini ke saldo dompet sekarang
                </label>
                <PillButton
                  label="Simpan Uang Titipan"
                  icon={<Check className="w-4 h-4" />}
                  variant="lime"
                  expand
                  isLoading={isSaving}
                  disabled={
                    !title.trim() || !walletId || parseRupiahInput(amountText) <= 0
                  }
                  onClick={async () => {
                    setIsSaving(true);
                    try {
                      await onAddEntrusted({
                        walletId,
                        title: title.trim(),
                        ownerName: subtitleInput.trim() || "Teman",
                        purpose,
                        amount: parseRupiahInput(amountText),
                        alsoCreditWallet: adjustWalletFlag,
                      });
                      resetForms();
                    } finally {
                      setIsSaving(false);
                    }
                  }}
                />
              </>
            )}

            {/* RELEASE ENTRUSTED */}
            {modalMode === "releaseEntrusted" && selectedFund && (
              <>
                <CurrencyInput
                  label="Nominal Disalurkan / Dikembalikan"
                  value={amountText}
                  onChange={setAmountText}
                />
                <label className="flex items-center gap-2.5 text-xs font-semibold text-[#111315] cursor-pointer">
                  <input
                    type="checkbox"
                    checked={adjustWalletFlag}
                    onChange={(e) => setAdjustWalletFlag(e.target.checked)}
                    className="w-4 h-4 accent-[#111315]"
                  />
                  Kurangi saldo dompet terkait saat menyalurkan
                </label>
                <PillButton
                  label="Konfirmasi Salurkan"
                  icon={<Check className="w-4 h-4" />}
                  variant="lime"
                  expand
                  isLoading={isSaving}
                  disabled={parseRupiahInput(amountText) <= 0}
                  onClick={async () => {
                    setIsSaving(true);
                    try {
                      await onReleaseEntrusted({
                        fundId: selectedFund.id,
                        releaseAmount: parseRupiahInput(amountText),
                        alsoDebitWallet: adjustWalletFlag,
                      });
                      resetForms();
                    } finally {
                      setIsSaving(false);
                    }
                  }}
                />
              </>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
