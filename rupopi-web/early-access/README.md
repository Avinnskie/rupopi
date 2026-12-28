# Early Access Rupopi

Pendaftaran waitlist di `/early-access` dan pengelolaannya di `/admin` (Control Center).
Pendaftaran **tertutup** sampai semua syarat di bagian "Membuka pendaftaran" terpenuhi.

## Mencoba di komputer sendiri

Butuh Node 22 ke atas dan Java 21 ke atas. Datanya hanya ada di emulator dan hilang saat dimatikan.

```bash
npm install
npm run early:dev     # buka http://localhost:3000/early-access/ dan /admin/
npm run early:test    # semua tes, sekitar 1 menit
```

## Alur data

```
Browser pendaftar ─► /api/early-access/* ─┐
                                          ├─► server Next.js ─► Firestore proyek Early Access
Browser admin ─────► /api/admin/* ────────┘
```

Browser tidak pernah menyentuh database. `firestore.rules` menolak semua akses langsung, dan server
menolak menyala kalau proyeknya sama dengan proyek data keuangan (`sakuflow-42219`).

## Isi database

| Koleksi | Isi |
| --- | --- |
| `registrations/{id}` | `email`, `nickname`, `answers`, `status`, `cohort`, `holdsSeat`, `verifiedAt`, `createdAt`, `statusAt`, `purgeAfter`, serta hash tautan pribadi dan tautan verifikasi |
| `emailIndex/{hmac email}` | Id pendaftaran. Menahan email yang sama didaftarkan dua kali |
| `settings/quota` | `total`, `capacity` dan `used` per batch |
| `auditLog/{id}` | Siapa mengubah apa dan kapan. Tanpa email, nama, atau jawaban |
| `rateLimits/{hmac}` | Penghitung percobaan. Alamat IP hanya tersimpan sebagai kode acak |

## Status

```
Pending Review ─► Waitlisted ─► Approved ─► Invited ─► Activated
      └────────────────────────────▲          │            │
      └─► Rejected ─► Waitlisted              └─► Revoked ◄┘
```

- Withdrawn bisa dipilih dari semua status yang masih berjalan, oleh peserta atau admin.
- Kursi terpakai sejak Approved. Status, kursi, dan catatan perubahan ditulis dalam satu transaksi.
- Approved yang batal langsung mengembalikan kursinya. Setelah Invited, kursi ditahan sampai admin
  menekan **Bebaskan kursi**, karena akses di TestFlight atau Google Play harus dicabut dulu.
- Invited hanya bisa dipilih setelah peserta memastikan emailnya lewat tautan verifikasi.
- Tidak ada yang membuat akun Firebase Auth atau memberi akses aplikasi secara otomatis.

## Membuka pendaftaran

1. Buat proyek Firebase baru (paket gratis cukup), lalu aktifkan Firestore dan masuk dengan Google.
2. Pasang aturannya ke proyek baru itu, bukan ke proyek aplikasi:
   `npx firebase-tools deploy --only firestore:rules --config early-access/firebase.json --project <proyek-baru>`
3. Tambahkan domain situs di Authentication > Settings > Authorized domains.
4. Isi variabel dari `env.example` di Vercel. Coba dulu di Preview dengan `EARLY_ACCESS_REGISTRATION=trial`.
5. Baca `/early-access/privasi/`, perbaiki isinya kalau perlu, lalu isi `EARLY_ACCESS_APPROVED_NOTICE`.
6. Terakhir, `EARLY_ACCESS_REGISTRATION=open` di Production, lalu deploy ulang.

Menutup lagi: ubah nilainya menjadi `closed` dan deploy ulang. Peserta lama tetap bisa mundur dan
menghapus datanya.

Situs ini sekarang butuh server Next.js, jadi folder `out/` dan hosting statis di `firebase.json`
tidak dipakai lagi.
