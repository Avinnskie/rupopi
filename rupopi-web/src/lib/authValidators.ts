export interface PasswordStrength {
  score: 0 | 1 | 2 | 3 | 4;
  label: string;
  hint: string;
}

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export function validateName(value: string): string | null {
  const trimmed = value.trim();
  if (!trimmed) return "Nama lengkap wajib diisi.";
  if (trimmed.length < 2) return "Nama minimal 2 karakter.";
  return null;
}

export function validateEmail(value: string): string | null {
  const trimmed = value.trim();
  if (!trimmed) return "Email wajib diisi.";
  if (!EMAIL_RE.test(trimmed)) return "Format email tidak valid.";
  return null;
}

export function validateLoginPassword(value: string): string | null {
  if (!value) return "Kata sandi wajib diisi.";
  return null;
}

export function validateSignUpPassword(value: string): string | null {
  if (!value) return "Kata sandi wajib diisi.";
  if (value.length < 8) return "Minimal 8 karakter.";
  if (!/[A-Za-z]/.test(value) || !/\d/.test(value)) {
    return "Gunakan kombinasi huruf dan angka.";
  }
  return null;
}

export function validateConfirmPassword(
  password: string,
  confirm: string
): string | null {
  if (!confirm) return "Konfirmasi kata sandi wajib diisi.";
  if (password !== confirm) return "Konfirmasi kata sandi tidak cocok.";
  return null;
}

export function evaluatePasswordStrength(password: string): PasswordStrength {
  if (!password) {
    return { score: 0, label: "Belum diisi", hint: "Minimal 8 karakter huruf & angka" };
  }
  let pts = 0;
  if (password.length >= 8) pts += 1;
  if (password.length >= 11) pts += 1;
  if (/[A-Z]/.test(password) && /[a-z]/.test(password)) pts += 1;
  if (/\d/.test(password) && /[^A-Za-z0-9]/.test(password)) pts += 1;

  if (pts <= 1) return { score: 1, label: "Lemah", hint: "Tambahkan huruf besar & angka" };
  if (pts === 2) return { score: 2, label: "Cukup", hint: "Tambahkan simbol agar lebih aman" };
  if (pts === 3) return { score: 3, label: "Kuat", hint: "Kata sandi sudah aman" };
  return { score: 4, label: "Sangat Kuat", hint: "Perlindungan akun optimal" };
}

export function mapFirebaseAuthError(err: unknown): string {
  const code =
    typeof err === "object" && err !== null && "code" in err
      ? String((err as { code?: string }).code ?? "")
      : "";

  switch (code) {
    case "auth/invalid-credential":
    case "auth/wrong-password":
    case "auth/user-not-found":
      return "Email atau kata sandi tidak cocok.";
    case "auth/email-already-in-use":
      return "Email ini sudah terdaftar. Silakan masuk dengan akun tersebut.";
    case "auth/weak-password":
      return "Kata sandi terlalu lemah. Gunakan minimal 8 karakter.";
    case "auth/invalid-email":
      return "Format alamat email tidak valid.";
    case "auth/popup-closed-by-user":
    case "auth/cancelled-popup-request":
      return "Proses masuk Google dibatalkan.";
    case "auth/popup-blocked":
      return "Popup diblokir browser. Mengalihkan ke halaman masuk Google...";
    case "auth/unauthorized-domain":
      return "Domain belum diizinkan di Firebase Authentication. Tambahkan domain ini di Authorized Domains.";
    case "auth/too-many-requests":
      return "Terlalu banyak percobaan. Tunggu beberapa menit lalu coba lagi.";
    case "auth/network-request-failed":
      return "Koneksi internet bermasalah. Periksa jaringan Anda.";
    case "auth/requires-recent-login":
      return "Demi keamanan, silakan masuk ulang sebelum melakukan aksi ini.";
    default:
      return err instanceof Error && err.message
        ? err.message
        : "Terjadi kesalahan autentikasi. Silakan coba lagi.";
  }
}
