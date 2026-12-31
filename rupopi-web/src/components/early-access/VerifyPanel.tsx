"use client";

import React, { useEffect, useState } from "react";

import { BUTTON } from "@/components/landing/styles";
import { ApiError, newManageToken, post, useHashToken } from "@/lib/early-access/client";
import type { ParticipantView } from "@/lib/early-access/types";
import { Message } from "./ManagePanel";
import { RULE } from "./Paper";
import { PrivateLink } from "./PrivateLink";

const API = "/api/early-access/verify/";

/**
 * Tidak langsung mengonfirmasi saat dibuka: pemindai email sering membuka
 * tautan lebih dulu daripada orangnya.
 */
export function VerifyPanel() {
  const token = useHashToken();
  const [person, setPerson] = useState<ParticipantView | null>(null);
  const [problem, setProblem] = useState("");
  const [isBusy, setBusy] = useState(false);
  const [result, setResult] = useState<{ manageToken: string } | "denied" | null>(null);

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

  const answer = async (isMine: boolean) => {
    if (isBusy) return;
    setBusy(true);
    setProblem("");
    const manageToken = newManageToken();
    try {
      await post(API, isMine ? { token, action: "confirm", manageToken } : { token, action: "deny" });
      setResult(isMine ? { manageToken } : "denied");
    } catch (e) {
      setProblem((e as ApiError).message);
    } finally {
      setBusy(false);
    }
  };

  if (result === "denied") {
    return (
      <Message title="Sudah kami hapus" mood="calm">
        <p>Pendaftaran dengan emailmu sudah dihapus. Maaf sudah mengganggu, kamu tidak akan dihubungi lagi.</p>
      </Message>
    );
  }
  if (result) {
    return (
      <Message title="Emailmu sudah dipastikan" mood="happy">
        <p>Undangan dan cara memasangnya kami kirim ke email yang sama.</p>
        <div className={`${RULE} mt-7 pt-7 text-ink-main`}>
          <PrivateLink token={result.manageToken} />
        </div>
        <p className="mt-5 text-[15px]">Tautan pribadi yang lama sudah tidak berlaku.</p>
      </Message>
    );
  }
  if (token === "" || (problem && !person)) {
    return (
      <Message title="Tautannya tidak bisa dibuka" mood="worried">
        <p role="alert">{problem || "Buka lagi langsung dari email yang kami kirim, ya."}</p>
      </Message>
    );
  }
  if (!person) {
    return (
      <Message title="Sebentar" mood="calm">
        <p role="status">Memeriksa tautanmu...</p>
      </Message>
    );
  }

  return (
    <Message title={person.nickname ? `Halo, ${person.nickname}` : "Halo"} mood="happy">
      <p>
        Email <strong className="text-ink-main">{person.emailHint}</strong> terpilih untuk Early Access Rupopi. Pastikan dulu
        kamu memang yang mendaftar.
      </p>
      {problem && (
        <p role="alert" className="mt-5 rounded-[16px] bg-danger-bg px-4 py-3 font-semibold text-ink-main">
          {problem}
        </p>
      )}
      <div className="mt-7 flex flex-col gap-3">
        <button
          type="button"
          aria-disabled={isBusy}
          onClick={() => answer(true)}
          className={`${BUTTON} w-full cursor-pointer bg-ink-fill text-white`}
        >
          Ya, aku yang mendaftar
        </button>
        <button
          type="button"
          aria-disabled={isBusy}
          onClick={() => answer(false)}
          className={`${BUTTON} w-full cursor-pointer whitespace-normal bg-mist text-ink-main`}
        >
          Bukan aku, hapus datanya
        </button>
      </div>
    </Message>
  );
}
