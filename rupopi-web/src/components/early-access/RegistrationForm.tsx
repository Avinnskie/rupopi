"use client";

import React, { useEffect, useRef, useState } from "react";
import Link from "next/link";

import type { RupiMood } from "@/components/landing/RupiMascot";
import { BUTTON, HEADING } from "@/components/landing/styles";
import { ApiError, newManageToken, post } from "@/lib/early-access/client";
import { NOTICE } from "@/lib/early-access/notice";
import {
  COMMITMENTS,
  FEATURES,
  FREQUENCIES,
  INTERVIEWS,
  labelOf,
  MAX_FEATURES,
  MAX_OBSTACLES,
  METHODS,
  OBSTACLES,
  PLATFORMS,
} from "@/lib/early-access/options";
import { validateRegistration, type FieldErrors, type Registration } from "@/lib/early-access/validate";
import { Choices, Consent, TextField } from "./fields";
import { Paper, RULE } from "./Paper";
import { PrivateLink } from "./PrivateLink";

type Draft = { [K in keyof Registration]?: Registration[K] | string | string[] | boolean | null };

const STEPS: readonly { title: string; fields: readonly (keyof Registration)[] }[] = [
  { title: "Kenalan dulu", fields: ["adult", "platform"] },
  { title: "Cara mencatatmu", fields: ["method", "frequency", "obstacles"] },
  { title: "Uji cobanya", fields: ["features", "commitment", "interview"] },
  { title: "Kirim undangannya ke mana?", fields: ["nickname", "email", "noticeVersion"] },
];

const AGE = [
  { value: "yes", label: "Ya, 18+" },
  { value: "no", label: "Belum" },
];

const TOTAL = STEPS.length;

export function RegistrationForm({ isTrial }: Readonly<{ isTrial: boolean }>) {
  const [draft, setDraft] = useState<Draft>({ nickname: "", email: "" });
  const [step, setStep] = useState(0);
  const [errors, setErrors] = useState<FieldErrors>({});
  const [problem, setProblem] = useState("");
  const [isSending, setSending] = useState(false);
  const [token, setToken] = useState("");
  const [isDone, setDone] = useState(false);

  const form = useRef<HTMLFormElement>(null);
  const heading = useRef<HTMLHeadingElement>(null);
  const openedAt = useRef(0);
  const trap = useRef<HTMLInputElement>(null);

  // Tombol kembali di HP mundur satu langkah, bukan membuang semua isian.
  useEffect(() => {
    openedAt.current = performance.now();
    const onPop = (e: PopStateEvent) => setStep(Number(e.state?.earlyAccessStep) || 0);
    window.addEventListener("popstate", onPop);
    return () => window.removeEventListener("popstate", onPop);
  }, []);

  const isFirst = useRef(true);
  useEffect(() => {
    if (isFirst.current) {
      isFirst.current = false;
      return;
    }
    heading.current?.focus({ preventScroll: true });
    heading.current?.scrollIntoView({ block: "start" });
  }, [step, isDone]);

  const list = (field: keyof Registration): string[] => {
    const value = draft[field];
    return Array.isArray(value) ? value : typeof value === "string" && value ? [value] : [];
  };

  const set = (field: keyof Registration, value: Draft[keyof Registration]) => {
    setDraft((d) => ({ ...d, [field]: value }));
    setErrors((e) => ({ ...e, [field]: undefined }));
    setProblem("");
  };

  const showErrors = (found: FieldErrors) => {
    setErrors(found);
    requestAnimationFrame(() => form.current?.querySelector<HTMLElement>("[data-invalid]")?.focus());
  };

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (isSending) return;
    const checked = validateRegistration(draft, NOTICE.version);
    const found: FieldErrors = checked.ok ? {} : checked.errors;
    const here = Object.fromEntries(
      STEPS[step].fields.filter((f) => found[f]).map((f) => [f, found[f]])
    ) as FieldErrors;
    if (Object.keys(here).length > 0) {
      showErrors(here);
      return;
    }
    if (step < TOTAL - 1) {
      window.history.pushState({ ...window.history.state, earlyAccessStep: step + 1 }, "");
      setStep(step + 1);
      return;
    }
    // Bisa terjadi kalau halamannya sempat dimuat ulang di tengah pengisian.
    if (!checked.ok) {
      const missing = STEPS.findIndex((s) => s.fields.some((f) => found[f]));
      setErrors(found);
      setStep(Math.max(0, missing));
      return;
    }

    const key = token || newManageToken();
    setToken(key);
    setSending(true);
    setProblem("");
    try {
      await post("/api/early-access/register/", {
        answers: checked.value,
        manageToken: key,
        website: trap.current?.value ?? "",
        elapsedMs: Math.round(performance.now() - openedAt.current),
      });
      setDone(true);
    } catch (error) {
      const { message, fields } = error as ApiError;
      setProblem(message);
      if (fields && Object.keys(fields).length > 0) showErrors(fields as FieldErrors);
    } finally {
      setSending(false);
    }
  };

  const mood: RupiMood = isDone ? "happy" : draft.adult === false ? "worried" : step === TOTAL - 1 ? "shy" : "calm";

  if (isDone) {
    const rows = [
      ["HP", labelOf(PLATFORMS, list("platform")[0])],
      ["Cara mencatat", labelOf(METHODS, list("method")[0])],
      ["Mau coba", list("features").map((f) => labelOf(FEATURES, f)).join(", ")],
      ["Undangan ke", String(draft.email).trim()],
    ];
    return (
      <Paper mood={mood}>
        <h2 ref={heading} tabIndex={-1} className={`${HEADING} max-w-[9em] scroll-mt-40 text-[34px] focus:outline-none tab:text-[40px]`}>
          Pendaftaranmu masuk
        </h2>
        <p className="mt-4 text-[17px] leading-relaxed text-ink-soft">
          Ini belum undangan. Kami tinjau dulu, lalu yang terpilih dihubungi lewat email. Sampai saat itu belum ada
          aplikasi yang perlu diunduh.
        </p>
        <dl className={`${RULE} mt-7 flex flex-col gap-2.5 pt-6 text-[16px]`}>
          {rows.map(([name, value]) => (
            <div key={name} className="flex justify-between gap-6">
              <dt className="shrink-0 text-ink-soft">{name}</dt>
              <dd className="min-w-0 break-words text-right font-semibold">{value}</dd>
            </div>
          ))}
        </dl>
        <div className={`${RULE} mt-7 pt-7`}>
          <PrivateLink token={token} />
        </div>
        <p className="mt-5 text-[15px] leading-relaxed text-ink-soft">
          Pernah mendaftar dengan email yang sama? Pendaftaran pertamamu yang dipakai, jadi simpan tautan yang pertama.
        </p>
      </Paper>
    );
  }

  const isTooYoung = draft.adult === false;

  return (
    <Paper mood={mood}>
      <form ref={form} onSubmit={submit} noValidate className="flex flex-col gap-8">
        <div>
          <p className="text-[15px] font-semibold text-ink-soft">
            Langkah {step + 1} dari {TOTAL}
          </p>
          <h2 ref={heading} tabIndex={-1} className={`${HEADING} mt-2 scroll-mt-48 text-balance text-[30px] focus:outline-none tab:text-[36px]`}>
            {STEPS[step].title}
          </h2>
        </div>
        <div className="-mt-3 flex gap-1.5" aria-hidden>
          {STEPS.map((s, i) => (
            <span key={s.title} className={`h-2 flex-1 rounded-full transition-colors duration-300 ${i <= step ? "bg-ink-main" : "bg-ink-main/12"}`} />
          ))}
        </div>

        {isTrial && (
          <p className="rounded-[16px] bg-tint-sky px-4 py-3 text-[15px] font-semibold text-ink-main">
            Mode percobaan. Isi dengan data contoh, bukan data asli.
          </p>
        )}

        {step === 0 && (
          <>
            <Choices
              legend="Usiamu sudah 18 tahun?"
              choices={AGE}
              columns={2}
              value={draft.adult === undefined ? [] : [draft.adult ? "yes" : "no"]}
              error={isTooYoung ? undefined : errors.adult}
              onChange={([v]) => set("adult", v === "yes")}
            />
            {isTooYoung ? (
              <p role="status" className="text-[17px] leading-relaxed">
                Uji coba tahap ini baru untuk 18 tahun ke atas. Terima kasih sudah tertarik, sampai ketemu saat Rupopi
                dirilis. Tidak ada datamu yang kami simpan.
              </p>
            ) : (
              <Choices
                legend="HP yang kamu pakai sehari-hari?"
                choices={PLATFORMS}
                columns={2}
                value={list("platform")}
                error={errors.platform}
                onChange={([v]) => set("platform", v)}
              />
            )}
          </>
        )}

        {step === 1 && (
          <>
            <Choices
              legend="Sekarang kamu mencatat keuangan pakai apa?"
              choices={METHODS}
              value={list("method")}
              error={errors.method}
              onChange={([v]) => set("method", v)}
            />
            <Choices
              legend="Dalam seminggu, berapa hari kamu mencatat?"
              choices={FREQUENCIES}
              columns={2}
              value={list("frequency")}
              error={errors.frequency}
              onChange={([v]) => set("frequency", v)}
            />
            <Choices
              legend="Apa yang paling menghambat?"
              hint={`Pilih paling banyak ${MAX_OBSTACLES}.`}
              choices={OBSTACLES}
              max={MAX_OBSTACLES}
              value={list("obstacles")}
              error={errors.obstacles}
              onChange={(v) => set("obstacles", v)}
            />
          </>
        )}

        {step === 2 && (
          <>
            <Choices
              legend="Fitur mana yang paling ingin kamu coba?"
              hint={`Pilih paling banyak ${MAX_FEATURES}.`}
              choices={FEATURES}
              max={MAX_FEATURES}
              value={list("features")}
              error={errors.features}
              onChange={(v) => set("features", v)}
            />
            <Choices
              legend="Bersedia mencoba Rupopi selama 14 hari?"
              choices={COMMITMENTS}
              value={list("commitment")}
              error={errors.commitment}
              onChange={([v]) => set("commitment", v)}
            />
            <Choices
              legend="Boleh kami ajak ngobrol setelahnya?"
              hint="Opsional. Tidak memengaruhi terpilih atau tidaknya kamu."
              choices={INTERVIEWS}
              columns={2}
              value={list("interview")}
              error={errors.interview}
              onChange={([v]) => set("interview", v)}
            />
          </>
        )}

        {step === 3 && (
          <>
            <TextField
              label="Nama panggilan"
              hint="Opsional."
              value={String(draft.nickname)}
              error={errors.nickname}
              autoComplete="nickname"
              maxLength={40}
              onChange={(v) => set("nickname", v)}
            />
            <TextField
              label="Email"
              hint={
                draft.platform === "iphone"
                  ? "Undangannya dikirim ke sini. Pengguna iPhone mengakses Rupopi lewat versi web/PWA (app.rupopi.com) dengan email ini."
                  : "Undangannya dikirim ke sini. Pakai email akun Google di HP-mu, ya."
              }
              type="email"
              inputMode="email"
              autoComplete="email"
              autoCapitalize="none"
              spellCheck={false}
              placeholder="nama@gmail.com"
              value={String(draft.email)}
              error={errors.email}
              onChange={(v) => set("email", v)}
            />
            <Consent
              checked={draft.noticeVersion === NOTICE.version}
              error={errors.noticeVersion}
              onChange={(on) => set("noticeVersion", on ? NOTICE.version : undefined)}
            >
              Aku sudah membaca dan menyetujui{" "}
              <Link
                href="/early-access/privasi/"
                target="_blank"
                className="font-bold underline decoration-2 underline-offset-[5px]"
              >
                pemberitahuan privasi penelitian
              </Link>
              .
            </Consent>
          </>
        )}

        {/* Jebakan untuk robot. Tidak terlihat dan tidak terbaca pembaca layar. */}
        <div className="absolute -left-[9999px]" aria-hidden>
          <label>
            Situs web
            <input ref={trap} name="website" tabIndex={-1} autoComplete="off" />
          </label>
        </div>

        {problem && (
          <p role="alert" className="rounded-[16px] bg-danger-bg px-4 py-3 text-[16px] font-semibold text-ink-main">
            {problem}
          </p>
        )}

        {!isTooYoung && (
          <div className="flex flex-col-reverse gap-2.5 tab:flex-row">
            {step > 0 && (
              <button
                type="button"
                onClick={() => window.history.back()}
                className={`${BUTTON} cursor-pointer bg-mist text-ink-main`}
              >
                Kembali
              </button>
            )}
            <button type="submit" aria-disabled={isSending} className={`${BUTTON} flex-1 cursor-pointer bg-ink-fill text-white`}>
              {step < TOTAL - 1 ? "Lanjut" : isSending ? "Mengirim..." : "Daftar Early Access"}
            </button>
          </div>
        )}
      </form>
    </Paper>
  );
}
