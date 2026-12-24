# Panduan Rigging Maskot Rupi di Rive (`https://rive.app`)

Aplikasi Flutter **Rupopi** sudah terintegrasi penuh dengan **`rive: ^0.14.11`** (`RiveRuntimeService.warmUp()` pada `main.dart` + `RiveWidgetBuilder` + `RiveWidget` + **Dual Binding**: Data Binding ViewModel & State Machine Inputs) melalui atom `RupiInteractiveMascot` (`lib/src/components/atoms/rupi_rive_mascot.dart`).

Selama file `assets/rive/rupi_mascot.riv` belum diekspor dari Rive Editor, aplikasi otomatis menggunakan **Interactive Vector Rig** bawaan (eye-tracking sentuhan jari & input form, press squish, tap-to-jump + kilau mata bintang, kedipan mata alami, flutter telinga saat suara/loading, dan mode tutup mata *peek-a-boo* saat mengetik password atau menyembunyikan saldo). Begitu Anda menaruh `rupi_mascot.riv` di folder `assets/rive/`, runtime Flutter **otomatis beralih ke file Rive Anda sejak frame pertama tanpa ubah kode Dart**.

## 1. File Vektor Siap Impor ke Rive Editor
Tarik (drag & drop) kedua file SVG transparan (berlapis rapi dari Figma) berikut langsung ke kanvas di `https://rive.app`:
- `assets/rive/source/rupi_menyapa.svg` — Rupi mata normal (terpisah: `Banknote_Left`, `Banknote_Right`, `Wallet_Body`, `Eye_Left`, `Eye_Right`, `Smile`)
- `assets/rive/source/rupi_berbinar.svg` — Rupi mata bintang (`Eye_Left_Star`, `Eye_Right_Star`)

## 2. Kontrak Artboard, State Machine & Data Binding (Rive 0.14)
Di Rive Editor, Anda bebas memakai **Data Binding (ViewModel)** maupun **State Machine Inputs** biasa pada Artboard default (`176 x 154` atau `352 x 308`) dengan nama properti berikut:

| Nama Input / Properti | Tipe | Rentang / Fungsi di Aplikasi Rupopi |
|---|---|---|
| `isStarry` | Boolean | `true` pada layar berhasil mencatat, password kuat, & sesaat setelah Rupi diketuk |
| `isShy` | Boolean | `true` saat mengetik kata sandi tertutup di Login/Daftar & saat menyembunyikan saldo di Beranda |
| `isPressed` | Boolean | `true` saat pengguna menekan/menahan jari di atas Rupi (squish) |
| `mood` | Number | `0` Happy, `1` Celebrating, `2` Cautious, `3` Shy, `4` Chilly, `5` Sleepy, `6` Proud, `7` Wink |
| `lookX` | Number | `-100` (kiri) sampai `100` (kanan) — hubungkan ke Rive Joystick mata & parallax uang |
| `lookY` | Number | `-100` (atas) sampai `100` (bawah) — hubungkan ke Rive Joystick mata |
| `earLift` | Number | `-100` sampai `100` — menggerakkan telinga uang saat loading, lompat, dan rekam suara |
| `jump` | Trigger | Dipicu saat Rupi diketuk/dicolek atau saat mulai merekam suara |
| `celebrate` | Trigger | Dipicu tepat pada puncak klimaks layar pencatatan berhasil (`08E`) |

## 3. Cara Memasang File `.riv`
1. Di Rive Editor (`https://rive.app`), klik **Export -> For newest runtime (.riv)**.
2. Simpan hasilnya sebagai:
   `assets/rive/rupi_mascot.riv`
3. Jalankan ulang aplikasi (`flutter run`) agar aset `.riv` ikut terpaket — `RiveRuntimeService.warmUp()` otomatis memuat file `.riv` Anda saat aplikasi mulai!
