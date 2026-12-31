import type { Metadata } from "next";
import { connection } from "next/server";

import { HEADING } from "@/components/landing/styles";
import { NOTICE, RETENTION } from "@/lib/early-access/notice";
import { contact, operator, registrationMode } from "@/server/early-access/config";

export const metadata: Metadata = {
  title: "Pemberitahuan privasi Early Access",
  alternates: { canonical: "/early-access/privasi/" },
  robots: { index: false, follow: true },
};

/** Kalau isi halaman ini berubah, ganti juga NOTICE.version. */
export default async function PrivacyPage() {
  await connection();
  const isDraft = registrationMode() !== "open";
  const who = operator || "[nama penanggung jawab belum diisi]";
  const reach = contact || "[kontak belum diisi]";

  const sections: { title: string; body?: string; items?: string[] }[] = [
    {
      title: "Siapa yang mengelola",
      body: `Pendaftaran Early Access Rupopi dikelola oleh ${who}. Untuk pertanyaan atau permintaan soal datamu, hubungi ${reach}.`,
    },
    {
      title: "Data yang kami simpan",
      items: [
        "Email, untuk mengirim undangan dan memastikan undangannya sampai ke pemiliknya.",
        "Nama panggilan, kalau kamu mengisinya.",
        "Jawabanmu di formulir: jenis HP, cara dan frekuensi mencatat, hambatan, fitur yang ingin dicoba, serta kesediaan ikut uji coba dan wawancara.",
        "Pernyataan bahwa usiamu sudah 18 tahun, versi pemberitahuan ini, dan waktu kamu mendaftar.",
        "Kode acak dari alamat IP, untuk menahan pendaftaran berulang dari robot. Alamat IP aslinya tidak kami simpan, dan kodenya terhapus dalam beberapa hari.",
      ],
    },
    {
      title: "Yang tidak kami minta",
      body: "Kami tidak meminta saldo, nominal pemasukan, nomor rekening, mutasi, PIN, atau kata sandi. Kalau ada yang memintanya atas nama Rupopi, itu bukan kami.",
    },
    {
      title: "Untuk apa",
      body: "Data ini hanya dipakai untuk memilih peserta uji coba, mengirim undangan, dan memahami kebiasaan mencatat calon pengguna secara umum. Tidak dijual, tidak dipakai untuk iklan, dan tidak dihubungkan dengan catatan keuangan di aplikasi Rupopi.",
    },
    {
      title: "Dasarnya persetujuanmu",
      body: "Kami memprosesnya karena kamu menyetujuinya di formulir. Persetujuan itu bisa kamu tarik kapan saja, tanpa memengaruhi hal lain di Rupopi. Wawancara selalu opsional.",
    },
    {
      title: "Di mana disimpan dan siapa yang bisa melihat",
      body: "Datanya ada di Firebase (Google), terpisah dari database catatan keuangan pengguna Rupopi. Situs ini berjalan di Vercel. Server keduanya bisa berada di luar Indonesia. Yang bisa membukanya hanya pengelola yang namanya terdaftar di server kami.",
    },
    {
      title: "Berapa lama",
      items: [
        `Masih di daftar tunggu: paling lama ${RETENTION.waiting} hari sejak mendaftar.`,
        `Sudah terpilih tetapi belum mulai: paling lama ${RETENTION.waiting} hari sejak kabar terakhir dari kami.`,
        `Tidak terpilih, mundur, atau aksesnya dicabut: dihapus setelah ${RETENTION.closed} hari.`,
        `Ikut uji coba: dihapus ${RETENTION.afterPilot} hari setelah masa uji coba ${RETENTION.pilot} harimu selesai.`,
        "Catatan perubahan status tetap ada untuk pemeriksaan, tetapi tanpa nama, email, atau jawabanmu.",
      ],
    },
    {
      title: "Hakmu",
      body: `Lewat tautan pribadi yang muncul setelah mendaftar, kamu bisa melihat status, mundur, atau langsung menghapus datamu. Untuk memperbaiki isian, meminta salinan, atau kalau tautannya hilang, hubungi ${reach}. Hak ini juga dijamin UU No. 27 Tahun 2022 tentang Pelindungan Data Pribadi.`,
    },
    {
      title: "Kalau kamu terpilih",
      body: "Sebelum mulai memakai aplikasinya, kamu akan menerima penjelasan terpisah tentang data yang dicatat selama uji coba. Mendaftar di sini tidak otomatis menyetujui penjelasan itu, dan tidak membuatkan akun Rupopi.",
    },
  ];

  return (
    <article className="mx-auto max-w-[680px] rounded-[28px] bg-card px-5 py-9 text-ink-main transition-colors duration-300 tab:px-12 tab:py-14">
      {isDraft && (
        <p className="mb-7 rounded-[16px] bg-rupi px-4 py-3 text-[15px] font-semibold text-night">
          Draf, belum disetujui. Pendaftaran sungguhan belum dibuka.
        </p>
      )}
      <h1 className={`${HEADING} text-balance text-[clamp(2.2rem,6vw,3.4rem)]`}>Pemberitahuan privasi penelitian</h1>
      <p className="mt-4 text-[15px] text-ink-soft">
        Berlaku untuk pendaftaran Early Access. Versi {NOTICE.version}, diperbarui {NOTICE.updated}.
      </p>
      {sections.map(({ title, body, items }) => (
        <section key={title} className="mt-9 text-[17px] leading-relaxed">
          <h2 className="font-display text-[23px] font-bold tracking-[-0.01em]">{title}</h2>
          {body && <p className="mt-2 text-pretty">{body}</p>}
          {items && (
            <ul className="mt-2 flex list-disc flex-col gap-2 pl-5 marker:text-ink-main/40">
              {items.map((item) => (
                <li key={item}>{item}</li>
              ))}
            </ul>
          )}
        </section>
      ))}
    </article>
  );
}
