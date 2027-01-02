"use client";

import React, { useState } from "react";

import { ApiError, post } from "@/lib/early-access/client";
import { COHORTS, type Cohort } from "@/lib/early-access/options";
import type { Quota } from "@/lib/early-access/types";

/** Satu bulatan untuk satu kursi, terisi kuning kalau sudah dipakai. */
function Seats({ used, capacity }: Readonly<{ used: number; capacity: number }>) {
  return (
    <span className="flex flex-wrap gap-1.5" aria-hidden>
      {Array.from({ length: Math.max(capacity, used) }, (_, i) => (
        <span key={i} className={`size-5 rounded-full ${i < used ? "bg-rupi" : "bg-ink-main/10"}`} />
      ))}
    </span>
  );
}

function NumberInput({ label, value, max, onChange }: Readonly<{ label: string; value: string; max: number; onChange: (value: string) => void }>) {
  return (
    <label className="flex flex-col gap-1.5 text-[15px] font-semibold">
      {label}
      <input
        type="number"
        inputMode="numeric"
        min={0}
        max={max}
        value={value}
        onChange={(e) => onChange(e.target.value)}
        className="min-h-12 w-28 rounded-[14px] bg-mist px-4 text-[17px] text-ink-main focus:outline-3 focus:outline-ink-main"
      />
    </label>
  );
}

export function QuotaPanel({ quota, onChange }: Readonly<{ quota: Quota; onChange: (quota: Quota) => void }>) {
  const [draft, setDraft] = useState<Record<Cohort | "total", string> | null>(null);
  const [problem, setProblem] = useState("");
  const [isBusy, setBusy] = useState(false);
  const used = COHORTS.reduce((sum, c) => sum + quota.used[c.value], 0);

  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!draft || isBusy) return;
    setBusy(true);
    setProblem("");
    try {
      const capacity = { "batch-1": Number(draft["batch-1"]), "batch-2": Number(draft["batch-2"]) };
      const { quota: next } = await post<{ quota: Quota }>("/api/cica/quota/", { total: Number(draft.total), capacity });
      onChange(next);
      setDraft(null);
    } catch (error) {
      setProblem((error as ApiError).message);
    } finally {
      setBusy(false);
    }
  };

  return (
    <section aria-label="Kuota peserta" className="rounded-[20px] border border-line bg-card px-5 py-5 text-ink-main tab:px-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h2 className="text-[20px] font-bold">
          {used} dari {quota.total} kursi terpakai
        </h2>
        {!draft && (
          <button
            type="button"
            onClick={() =>
              setDraft({
                total: String(quota.total),
                "batch-1": String(quota.capacity["batch-1"]),
                "batch-2": String(quota.capacity["batch-2"]),
              })
            }
            className="min-h-11 cursor-pointer rounded-full bg-mist px-5 text-[15px] font-semibold text-ink-main"
          >
            Ubah kuota
          </button>
        )}
      </div>

      {draft ? (
        <form onSubmit={save} noValidate className="mt-5 flex flex-col gap-4">
          <div className="flex flex-wrap gap-4">
            <NumberInput label="Total" value={draft.total} max={quota.ceiling} onChange={(v) => setDraft({ ...draft, total: v })} />
            {COHORTS.map((c) => (
              <NumberInput
                key={c.value}
                label={c.label}
                value={draft[c.value]}
                max={quota.ceiling}
                onChange={(v) => setDraft({ ...draft, [c.value]: v })}
              />
            ))}
          </div>
          <p className="text-[15px] text-ink-soft">Paling banyak {quota.ceiling}. Batas ini hanya bisa diubah di pengaturan server.</p>
          {problem && (
            <p role="alert" className="text-[15px] font-semibold text-danger-text">
              {problem}
            </p>
          )}
          <div className="flex gap-2">
            <button type="submit" aria-disabled={isBusy} className="min-h-12 cursor-pointer rounded-full bg-ink-fill px-6 font-semibold text-white">
              Simpan kuota
            </button>
            <button type="button" onClick={() => setDraft(null)} className="min-h-12 cursor-pointer rounded-full bg-mist px-6 font-semibold text-ink-main">
              Batal
            </button>
          </div>
        </form>
      ) : (
        <div className="mt-5 grid gap-6 tab:grid-cols-[1fr_2fr]">
          {COHORTS.map((c) => (
            <div key={c.value} className="flex flex-col gap-2.5">
              <p className="text-[15px] font-semibold">
                {c.label}{" "}
                <span className="font-medium text-ink-soft">
                  {quota.used[c.value]} dari {quota.capacity[c.value]}
                </span>
              </p>
              <Seats used={quota.used[c.value]} capacity={quota.capacity[c.value]} />
            </div>
          ))}
        </div>
      )}
    </section>
  );
}
