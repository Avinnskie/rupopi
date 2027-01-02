import Link from "next/link";

import { ThemeToggle } from "@/components/atoms";
import { RupiMascot } from "@/components/landing/RupiMascot";
import { BUTTON, HEADING } from "@/components/landing/styles";

const SECTIONS = [
  {
    title: "1. Ruang Lingkup & Status Beta",
    body: "Kebijakan privasi ini berlaku untuk aplikasi Rupopi di Android (aplikasi native) dan iPhone (Progressive Web App di app.rupopi.com), serta situs resmi www.rupopi.com. Selama masa closed beta, akses aplikasi dibatasi untuk peserta terpilih.",
  },
  {
    title: "2. Data yang Kamu Simpan di Rupopi",
    body: "Saat memakai Rupopi, catatan keuangan yang kamu masukkan (dompet, transaksi, budget, tabungan, tagihan, titipan, dan dompet bersama) disimpan ke akun pribadimu di Google Firebase (wilayah Asia Tenggara — Jakarta) agar tersinkronisasi antar perangkat dan terisolasi per pengguna melalui aturan keamanan server.",
  },
  {
    title: "3. Foto Struk, Kamera & Suara",
    body: "Pemindaian struk di Android maupun versi PWA berjalan langsung di perangkatmu (on-device ML Kit di Android dan Tesseract WebAssembly lokal di PWA). Foto struk dan hasil baca mentah tidak dikirim ke server analitik atau pihak ketiga. Untuk fitur catat suara, pengenalan ucapan memakai layanan speech-to-text bawaan sistem operasi perangkatmu.",
  },
  {
    title: "4. Analitik Produk Tanpa Data Keuangan",
    body: "Dengan persetujuanmu yang dapat dimatikan kapan saja, Rupopi mencatat sinyal penggunaan fitur secara pseudonim (contoh: metode pencatatan, selesainya onboarding, atau kode error teknis) untuk meningkatkan kenyamanan aplikasi. Rupopi tidak pernah mengirim nominal uang, saldo, deskripsi transaksi, nama toko, isi struk, rekaman suara, email, PIN, atau nomor rekening ke analitik produk.",
  },
  {
    title: "5. Keamanan & Penyimpanan Lokal",
    body: "Akses cloud dilindungi autentikasi Firebase, aturan kepemilikan ketat, dan pembatasan akses closed beta. Sebagian cache disimpan lokal di perangkat untuk mendukung pencatatan saat sinyal lemah; gunakan kunci layar HP dan PIN aplikasi Rupopi untuk perlindungan tambahan.",
  },
  {
    title: "6. Hak Akses & Penghapusan Akun",
    body: "Kamu berhak menghapus akun beserta seluruh catatan cloud-mu kapan saja langsung dari aplikasi (Profil → Hapus Akun) atau melalui halaman web resmi kami meskipun akses betamu sudah tidak aktif atau aplikasinya sudah dicopot.",
  },
];

export function PrivacyPolicyTemplate({
  operator,
  contact,
}: Readonly<{ operator: string; contact: string }>) {
  return (
    <main className="mx-auto flex min-h-svh max-w-[760px] flex-col gap-8 px-gutter pb-24 pt-[max(24px,env(safe-area-inset-top,0px))] text-ink-main">
      <header className="flex items-center justify-between gap-4">
        <Link href="/" className={`${HEADING} inline-flex items-center gap-2.5 text-[22px]`}>
          <RupiMascot className="w-[36px]" />
          Rupopi
        </Link>
        <ThemeToggle variant="surface" />
      </header>

      <div>
        <p className="text-[14px] font-semibold text-ink-soft">Terakhir diperbarui: 1 Januari 2027</p>
        <h1 className={`${HEADING} mt-2 text-[clamp(2.2rem,6vw,3.4rem)]`}>Kebijakan Privasi Rupopi</h1>
        <p className="mt-4 text-[17px] leading-relaxed text-ink-soft">
          Rupopi dibangun sebagai teman keuangan harian yang menghormati privasimu. Ringkasan ini menjelaskan data apa
          saja yang diproses, bagaimana kami melindunginya, dan bagaimana cara menghapusnya.
        </p>
      </div>

      <div className="flex flex-col gap-4">
        {SECTIONS.map((s) => (
          <section key={s.title} className="rounded-[24px] bg-card p-6">
            <h2 className="text-[19px] font-bold">{s.title}</h2>
            <p className="mt-2.5 text-[16px] leading-relaxed text-ink-soft">{s.body}</p>
          </section>
        ))}
      </div>

      <section className="rounded-[24px] bg-card p-6">
        <h2 className="text-[19px] font-bold">7. Penanggung Jawab &amp; Kontak</h2>
        <p className="mt-2.5 text-[16px] leading-relaxed text-ink-soft">
          Pengelola: <strong className="text-ink-main">{operator || "Tim Rupopi"}</strong>
          <br />
          Kontak privasi &amp; dukungan: <strong className="text-ink-main">{contact || "privacy@rupopi.com"}</strong>
        </p>
        <div className="mt-5 flex flex-wrap gap-3">
          <Link href="/hapus-akun/" className={`${BUTTON} bg-ink-fill text-white`}>
            Ajukan Penghapusan Akun &amp; Data
          </Link>
          <Link href="/early-access/privasi/" className={`${BUTTON} bg-mist text-ink-main`}>
            Privasi Riset Early Access
          </Link>
        </div>
      </section>
    </main>
  );
}
