"use client";

import React, { useEffect, useState } from "react";
import Link from "next/link";

import type { RupiMood } from "@/components/landing/RupiMascot";
import { BUTTON, HEADING } from "@/components/landing/styles";
import { ApiError, post, useHashToken } from "@/lib/early-access/client";
import { TRANSITIONS, type Status } from "@/lib/early-access/options";
import type { ParticipantView } from "@/lib/early-access/types";
import { Paper, RULE } from "./Paper";

const API = "/api/early-access/participant/";

const STATUS: Record<Status, { title: string; body: string; mood: RupiMood }> = {
  pending_review: {
    title: "Sedang ditinjau",
    body: "Pendaftaranmu sudah masuk dan menunggu giliran ditinjau. Belum ada yang perlu kamu lakukan.",
    mood: "calm",
  },
  waitlisted: {
    title: "Di daftar tunggu",
    body: "Kursinya terbatas, jadi kamu masuk daftar tunggu dulu. Kami hubungi lewat email kalau ada tempat.",
    mood: "calm",
  },
  approved: {
    title: "Kamu terpilih",
    body: "Tinggal memastikan emailmu. Kami kirim tautan verifikasinya, lalu undangannya menyusul.",
    mood: "happy",
  },
  invited: {
    title: "Undangan sudah dikirim",
    body: "Cek kotak masuk dan folder spam emailmu untuk cara memasang aplikasinya.",
    mood: "happy",
  },
  activated: {
    title: "Kamu sedang ikut uji coba",
    body: "Terima kasih sudah mencoba Rupopi. Ceritakan apa pun yang mengganjal, ya.",
    mood: "happy",
  },
  suspended: {
    title: "Akses ditangguhkan sementara",
    body: "Akses betamu sedang ditangguhkan sementara, tetapi kursimu masih disimpan. Hubungi tim Rupopi untuk pemulihan.",
    mood: "shy",
  },
  rejected: {
    title: "Belum terpilih",
    body: "Untuk tahap ini kami belum bisa mengajakmu. Terima kasih sudah mendaftar.",
    mood: "shy",
  },
  revoked: {
    title: "Aksesnya sudah dihentikan",
    body: "Akses uji cobamu sudah dihentikan. Hubungi kami kalau menurutmu ini keliru.",
    mood: "shy",
  },
  withdrawn: {
    title: "Kamu sudah mundur",
    body: "Datamu terhapus sendiri dalam 30 hari. Kamu juga bisa menghapusnya sekarang.",
    mood: "calm",
  },
};

type Ask = "withdraw" | "erase";
const ASK: Record<Ask, { open: string; question: string; confirm: string }> = {
  withdraw: {
    open: "Mundur dari Early Access",
    question: "Yakin mau mundur? Kamu tidak akan dihubungi lagi, dan datamu terhapus dalam 30 hari.",
    confirm: "Ya, aku mundur",
  },
  erase: {
    open: "Hapus dataku",
    question: "Yakin? Email, nama, dan semua jawabanmu langsung dihapus dan tidak bisa dikembalikan.",
    confirm: "Ya, hapus dataku",
  },
};

export function Message({ title, mood, children }: Readonly<{ title: string; mood: RupiMood; children: React.ReactNode }>) {
  return (
    <Paper mood={mood}>
      <h1 className={`${HEADING} max-w-[11em] text-balance text-[34px] tab:text-[40px]`}>{title}</h1>
      <div className="mt-4 text-[17px] leading-relaxed text-ink-soft">{children}</div>
    </Paper>
  );
}

export function ManagePanel() {
  const token = useHashToken();
  const [person, setPerson] = useState<ParticipantView | null>(null);
  const [problem, setProblem] = useState("");
  const [ask, setAsk] = useState<Ask | null>(null);
  const [isBusy, setBusy] = useState(false);
  const [isErased, setErased] = useState(false);

  useEffect(() => {
    if (!token) return;
    let isCurrent = true;
    post<{ participant: ParticipantView }>(API, { token, action: "view" })
      .then((r) => isCurrent && setPerson(r.participant))
      .catch((e: ApiError) => isCurrent && setProblem(e.message));
    return () => {
      isCurrent = false;
    };
  }, [token]);

  const run = async (action: Ask) => {
    if (isBusy) return;
    setBusy(true);
    setProblem("");
    try {
      const { participant } = await post<{ participant?: ParticipantView }>(API, { token, action });
      if (action === "erase") setErased(true);
      else if (participant) setPerson(participant);
      setAsk(null);
    } catch (e) {
      setProblem((e as ApiError).message);
    } finally {
      setBusy(false);
    }
  };

  if (isErased) {
    return (
      <Message title="Datamu sudah dihapus" mood="calm">
        <p>Email, nama, dan jawabanmu sudah tidak ada di penyimpanan kami. Tautan ini juga tidak berlaku lagi.</p>
        <Link href="/" className={`${BUTTON} mt-7 w-full bg-ink-fill text-white`}>
          Ke halaman utama
        </Link>
      </Message>
    );
  }
  if (token === "") {
    return (
      <Message title="Buka dari tautan pribadimu" mood="shy">
        <p>
          Halaman ini hanya bisa dibuka lewat tautan yang muncul setelah kamu mendaftar. Kalau tautannya hilang, kontak
          pengelolanya ada di{" "}
          <Link href="/early-access/privasi/" className="font-bold text-ink-main underline decoration-2 underline-offset-[5px]">
            pemberitahuan privasi
          </Link>
          .
        </p>
      </Message>
    );
  }
  if (!person) {
    return problem ? (
      <Message title="Tautannya tidak bisa dibuka" mood="worried">
        <p role="alert">{problem}</p>
      </Message>
    ) : (
      <Message title="Sebentar" mood="calm">
        <p role="status">Membuka pendaftaranmu...</p>
      </Message>
    );
  }

  const status = STATUS[person.status];
  const asks: Ask[] = TRANSITIONS[person.status].includes("withdrawn") ? ["withdraw", "erase"] : ["erase"];

  return (
    <Message title={status.title} mood={status.mood}>
      <p>{status.body}</p>
      <dl className={`${RULE} mt-7 flex flex-col gap-2.5 pt-6 text-[16px]`}>
        {person.nickname && (
          <div className="flex justify-between gap-6">
            <dt>Nama</dt>
            <dd className="font-semibold text-ink-main">{person.nickname}</dd>
          </div>
        )}
        <div className="flex justify-between gap-6">
          <dt>Email</dt>
          <dd className="min-w-0 break-all text-right font-semibold text-ink-main">{person.emailHint}</dd>
        </div>
        <div className="flex justify-between gap-6">
          <dt>Mendaftar</dt>
          <dd className="font-semibold text-ink-main">
            {new Date(person.createdAt).toLocaleDateString("id-ID", { dateStyle: "long" })}
          </dd>
        </div>
      </dl>
      <div className={`${RULE} mt-7 flex flex-col gap-3 pt-7`}>
        {problem && (
          <p role="alert" className="rounded-[16px] bg-danger-bg px-4 py-3 font-semibold text-ink-main">
            {problem}
          </p>
        )}
        {ask ? (
          <>
            <p className="font-semibold text-ink-main">{ASK[ask].question}</p>
            <button
              type="button"
              autoFocus
              aria-disabled={isBusy}
              onClick={() => run(ask)}
              className={`${BUTTON} w-full cursor-pointer bg-ink-fill text-white`}
            >
              {isBusy ? "Memproses..." : ASK[ask].confirm}
            </button>
            <button type="button" onClick={() => setAsk(null)} className={`${BUTTON} w-full cursor-pointer bg-mist text-ink-main`}>
              Tidak jadi
            </button>
          </>
        ) : (
          asks.map((a) => (
            <button key={a} type="button" onClick={() => setAsk(a)} className={`${BUTTON} w-full cursor-pointer bg-mist text-ink-main`}>
              {ASK[a].open}
            </button>
          ))
        )}
      </div>
    </Message>
  );
}
