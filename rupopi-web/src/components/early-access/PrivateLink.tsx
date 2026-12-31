"use client";

import React, { useState } from "react";

import { BUTTON } from "@/components/landing/styles";

/** Tautan pribadi untuk melihat status, mundur, atau menghapus data. */
export function PrivateLink({ token }: Readonly<{ token: string }>) {
  const [isCopied, setCopied] = useState(false);
  const url = `${window.location.origin}/early-access/kelola/#${token}`;

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(url);
      setCopied(true);
    } catch {
      setCopied(false);
    }
  };

  return (
    <div className="flex flex-col gap-3">
      <h3 className="text-[18px] font-bold">Simpan tautan pribadimu</h3>
      <p className="text-[16px] leading-relaxed text-ink-soft">
        Lewat tautan ini kamu bisa melihat status, mundur, atau menghapus datamu. Tautannya hanya muncul sekali di
        sini, dan jangan dibagikan ke orang lain.
      </p>
      <input
        readOnly
        value={url}
        aria-label="Tautan pribadi"
        onFocus={(e) => e.currentTarget.select()}
        className="min-h-[52px] w-full rounded-[16px] bg-mist px-4 text-[15px] font-medium text-ink-main focus:outline-3 focus:outline-ink-main"
      />
      <button type="button" onClick={copy} className={`${BUTTON} w-full cursor-pointer bg-rupi text-night`}>
        {isCopied ? "Tersalin" : "Salin tautan"}
      </button>
    </div>
  );
}
