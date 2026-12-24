"use client";

import React, { useState } from "react";
import { Check, Eye, EyeOff, Plus, X } from "lucide-react";

import {
  WALLET_THEME_STYLES,
  WALLET_TYPE_LABELS,
  type WalletCardTheme,
  type WalletModel,
  type WalletType,
} from "@/data";
import { AppInput, CurrencyInput, GlassSurface, PillButton } from "@/components/atoms";
import { DigitalWalletCard } from "@/components/molecules";
import { formatRupiah, parseRupiahInput } from "@/lib/formatters";

interface WalletsSectionProps {
  wallets: WalletModel[];
  totalBalance: number;
  hiddenWalletIds: Set<string>;
  areAllWalletBalancesHidden: boolean;
  onToggleWalletHidden: (walletId: string) => void;
  onToggleAllHidden: () => void;
  onAddWallet: (params: {
    name: string;
    type: WalletType;
    accountSuffix: string;
    initialBalance: number;
    themeKey: WalletCardTheme;
  }) => Promise<void>;
  onToggleFreeze: (walletId: string) => Promise<void>;
  onToggleActive: (walletId: string) => Promise<void>;
  onDeleteWallet: (walletId: string) => Promise<void>;
}

const THEME_KEYS: WalletCardTheme[] = [
  "yellow",
  "mint",
  "blue",
  "violet",
  "coral",
];

export function WalletsSection({
  wallets,
  totalBalance,
  hiddenWalletIds,
  areAllWalletBalancesHidden,
  onToggleWalletHidden,
  onToggleAllHidden,
  onAddWallet,
  onToggleFreeze,
  onToggleActive,
  onDeleteWallet,
}: WalletsSectionProps) {
  const [addOpen, setAddOpen] = useState(false);
  const [name, setName] = useState("");
  const [type, setType] = useState<WalletType>("bank");
  const [suffix, setSuffix] = useState("");
  const [balanceText, setBalanceText] = useState("");
  const [themeKey, setThemeKey] = useState<WalletCardTheme>("mint");
  const [isSaving, setIsSaving] = useState(false);

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    setIsSaving(true);
    try {
      await onAddWallet({
        name: name.trim(),
        type,
        accountSuffix: suffix.replace(/\D/g, "").slice(-4) || "0001",
        initialBalance: parseRupiahInput(balanceText),
        themeKey,
      });
      setName("");
      setSuffix("");
      setBalanceText("");
      setAddOpen(false);
    } finally {
      setIsSaving(false);
    }
  };

  return (
    <div className="space-y-4">
      {/* Total Active Balance Card: Flush-Left Text + Right Eye Toggle */}
      <GlassSurface showMeshGlow className="p-5">
        <div className="flex items-start justify-between gap-3">
          <div className="min-w-0 text-left">
            <p className="text-xs font-semibold text-[#7B838F]">
              Total Saldo Aktif
            </p>
            <p className="mt-1.5 text-[28px] font-extrabold tracking-[-0.03em] text-[#111315] tabular-nums-rupopi truncate">
              {areAllWalletBalancesHidden
                ? "Rp ******"
                : formatRupiah(totalBalance)}
            </p>
            <p className="mt-1 text-xs font-medium text-[#4B5563]">
              {wallets.filter((w) => w.isActive).length} dari {wallets.length}{" "}
              dompet aktif dihitung
            </p>
          </div>

          <button
            type="button"
            onClick={onToggleAllHidden}
            aria-label={
              areAllWalletBalancesHidden
                ? "Tampilkan semua saldo dompet"
                : "Sembunyikan semua saldo dompet"
            }
            className="w-10 h-10 rounded-full bg-white border border-[#E7EAE3] flex items-center justify-center text-[#111315] active:scale-95 transition-transform cursor-pointer shrink-0"
          >
            {areAllWalletBalancesHidden ? (
              <EyeOff className="w-[18px] h-[18px]" />
            ) : (
              <Eye className="w-[18px] h-[18px]" />
            )}
          </button>
        </div>

        <div className="mt-4">
          <PillButton
            label="Tambah Dompet Baru"
            icon={<Plus className="w-4 h-4" />}
            variant="darkSolid"
            compact
            onClick={() => setAddOpen(true)}
          />
        </div>
      </GlassSurface>

      {/* Digital Wallet Cards */}
      <div className="space-y-3.5">
        {wallets.map((w) => (
          <DigitalWalletCard
            key={w.id}
            wallet={w}
            isBalanceHidden={hiddenWalletIds.has(w.id)}
            canDelete={wallets.length > 1}
            onToggleHidden={() => onToggleWalletHidden(w.id)}
            onToggleFreeze={() => onToggleFreeze(w.id)}
            onToggleActive={() => onToggleActive(w.id)}
            onDelete={() => onDeleteWallet(w.id)}
          />
        ))}
      </div>

      {/* Add Wallet Modal */}
      {addOpen && (
        <div
          className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center"
          onClick={() => setAddOpen(false)}
        >
          <form
            onSubmit={handleCreate}
            onClick={(e) => e.stopPropagation()}
            className="animate-slide-up w-full max-w-[460px] rounded-t-[28px] sm:rounded-[28px] bg-white p-5 pb-safe max-h-[88dvh] overflow-y-auto shadow-2xl space-y-4"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-base font-extrabold text-[#111315]">
                Tambah Dompet / Rekening
              </h3>
              <button
                type="button"
                onClick={() => setAddOpen(false)}
                className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            <AppInput
              label="Nama Dompet"
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="Contoh: BCA Utama, GoPay, Tunai"
              required
            />

            <div>
              <p className="text-xs font-semibold text-[#7B838F] mb-1.5">
                Jenis Dompet
              </p>
              <div className="grid grid-cols-3 gap-2">
                {(["bank", "ewallet", "cash"] as WalletType[]).map((wt) => (
                  <button
                    key={wt}
                    type="button"
                    onClick={() => setType(wt)}
                    className={[
                      "rounded-2xl py-2.5 text-xs font-bold border cursor-pointer",
                      type === wt
                        ? "bg-[#111315] text-white border-[#111315]"
                        : "bg-[#F1F3EE] text-[#4B5563] border-transparent",
                    ].join(" ")}
                  >
                    {WALLET_TYPE_LABELS[wt]}
                  </button>
                ))}
              </div>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <CurrencyInput
                label="Saldo Awal"
                value={balanceText}
                onChange={setBalanceText}
                placeholder="0"
              />
              <AppInput
                label="4 Digit Akhir (opsional)"
                value={suffix}
                onChange={(e) =>
                  setSuffix(e.target.value.replace(/\D/g, "").slice(0, 4))
                }
                placeholder="1024"
                inputMode="numeric"
              />
            </div>

            <div>
              <p className="text-xs font-semibold text-[#7B838F] mb-2">
                Warna Kartu
              </p>
              <div className="flex items-center gap-3">
                {THEME_KEYS.map((tk) => (
                  <button
                    key={tk}
                    type="button"
                    onClick={() => setThemeKey(tk)}
                    aria-label={`Warna ${tk}`}
                    className={[
                      "w-10 h-10 rounded-full flex items-center justify-center transition-transform cursor-pointer",
                      themeKey === tk ? "scale-110 ring-2 ring-[#111315] ring-offset-2" : "",
                    ].join(" ")}
                    style={{ background: WALLET_THEME_STYLES[tk].gradient }}
                  >
                    {themeKey === tk && (
                      <Check
                        className="w-4 h-4"
                        style={{ color: WALLET_THEME_STYLES[tk].fg }}
                      />
                    )}
                  </button>
                ))}
              </div>
            </div>

            <div className="pt-1 pb-2">
              <PillButton
                type="submit"
                label="Simpan Dompet"
                icon={<Check className="w-4 h-4" />}
                variant="lime"
                expand
                isLoading={isSaving}
                disabled={!name.trim()}
              />
            </div>
          </form>
        </div>
      )}
    </div>
  );
}
