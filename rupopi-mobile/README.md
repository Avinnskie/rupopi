# SakuFlow — Aplikasi Manajemen Keuangan Pribadi (Flutter + Firebase)

Aplikasi manajemen keuangan mobile berbasis **Flutter** dengan gaya antarmuka **Neo-Fintech Dual-Tone**, arsitektur **Atomic Design**, **Google ML Kit On-Device OCR**, serta **Firebase Authentication (Email/Password + Google Sign-In) & Cloud Firestore Offline-First**.

## Fitur Utama

1. **AI Camera Scan Struk (Google ML Kit On-Device OCR — Gratis Tanpa API Key)**
   - Memindai foto struk dari kamera maupun galeri secara langsung di perangkat (Android & iOS).
   - *Smart Indonesian Receipt Parser* mendeteksi nama toko/merchant, tanggal, rincian item, kategori otomatis, dan nominal total belanja.
2. **Pencatatan Menabung & Target Tabungan (Savings Goals)**
   - Target tabungan dengan tenggat waktu, progres bar, rekomendasi nominal bulanan, dan setor langsung dari dompet pilihan.
3. **Multi-Dompet / Rekening (Tunai, Bank, E-Wallet)**
   - Kartu digital berkilau bertumpuk dengan fitur *freeze*, transfer antar dompet, toggle aktif/nonaktif, dan riwayat per dompet.
4. **Budget Bulanan per Kategori & Peringatan Limit**
   - Atur batas pengeluaran bulanan per kategori dengan peringatan dini (50%–95%) di pusat notifikasi dashboard.
5. **Tagihan Rutin & Hutang / Piutang**
   - Pencatatan tagihan bulanan, hutang, dan piutang dengan *countdown* jatuh tempo dan pelunasan penuh atau cicilan.
6. **Dashboard Analitik & Export CSV / Excel (`.xlsx`)**
   - Grafik batang Arus Kas 4 bulan terakhir, grafik donat per kategori, dan export file Excel 5-sheet serta CSV.
7. **Firebase Cloud Sync (Auth + Cloud Firestore) + Mode Offline/Demo**
   - Struktur koleksi terisolasi per pengguna di `/users/{uid}/...` dengan offline persistence otomatis dan aturan keamanan ketat di `firestore.rules`.

## Menjalankan Aplikasi

```bash
cd /Users/avinn/MyMain/coder/sakuflow
flutter pub get
flutter run
```

## Konfigurasi & Deploy Firebase (`sakuflow-42219`)

Project Firebase **`sakuflow-42219`** sudah terhubung langsung (Android & iOS SDK config, Cloud Firestore `asia-southeast2`, Auth Email/Password + Google Sign-In, dan `firestore.rules`).

```bash
# Deploy ulang Auth providers & Firestore security rules + indexes jika ada perubahan
npx -y firebase-tools@latest deploy --only auth,firestore --project sakuflow-42219
```

> **Catatan Google Sign-In Android:** Setelah pertama kali build Android debug, daftarkan SHA-1 debug keystore Anda (di `~/.android/debug.keystore`) agar Google Sign-In di Android aktif penuh:
> ```bash
> npx -y firebase-tools@latest apps:android:sha:create 1:73257602309:android:60e3df97cafa8131ffbb6c <SHA1_ANDA> --project sakuflow-42219
> ```
