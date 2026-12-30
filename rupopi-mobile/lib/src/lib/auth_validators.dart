/// Pure validation, password strength scoring, and localized Indonesian
/// Firebase Auth error translation for Rupopi's SaaS account system.
class PasswordStrength {
  const PasswordStrength({
    required this.score,
    required this.label,
    required this.hint,
  });

  /// 0 (empty) .. 4 (very strong)
  final int score;
  final String label;
  final String hint;

  bool get isAcceptable => score >= 2;
}

class AuthValidators {
  AuthValidators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  static String? validateName(String value) {
    final clean = value.trim();
    if (clean.isEmpty) return 'Nama lengkap wajib diisi.';
    if (clean.length < 2) return 'Nama minimal 2 karakter.';
    if (clean.length > 80) return 'Nama maksimal 80 karakter.';
    return null;
  }

  static String? validateEmail(String value) {
    final clean = value.trim();
    if (clean.isEmpty) return 'Email wajib diisi.';
    if (!_emailRegex.hasMatch(clean)) {
      return 'Format email belum valid (contoh: nama@email.com).';
    }
    return null;
  }

  static String? validateLoginPassword(String value) {
    if (value.isEmpty) return 'Kata sandi wajib diisi.';
    if (value.length < 6) return 'Kata sandi minimal 6 karakter.';
    return null;
  }

  static String? validateSignUpPassword(String value) {
    if (value.isEmpty) return 'Kata sandi wajib diisi.';
    if (value.length < 8) return 'Gunakan minimal 8 karakter agar akun aman.';
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(value);
    final hasDigit = RegExp(r'\d').hasMatch(value);
    if (!hasLetter || !hasDigit) {
      return 'Kombinasikan huruf dan angka untuk keamanan akun.';
    }
    return null;
  }

  static String? validateConfirmPassword(String password, String confirm) {
    if (confirm.isEmpty) return 'Ulangi kata sandi untuk konfirmasi.';
    if (password != confirm) return 'Konfirmasi kata sandi tidak cocok.';
    return null;
  }

  static PasswordStrength evaluatePasswordStrength(String password) {
    if (password.isEmpty) {
      return const PasswordStrength(
        score: 0,
        label: '',
        hint: 'Minimal 8 karakter dengan huruf & angka',
      );
    }

    var score = 0;
    if (password.length >= 6) score++;
    if (password.length >= 8) score++;
    if (RegExp(r'[A-Za-z]').hasMatch(password) &&
        RegExp(r'\d').hasMatch(password)) {
      score++;
    }
    if (password.length >= 10 &&
        (RegExp(r'[A-Z]').hasMatch(password) ||
            RegExp(r'[^A-Za-z0-9]').hasMatch(password))) {
      score++;
    }

    return switch (score) {
      <= 1 => const PasswordStrength(
          score: 1,
          label: 'Lemah',
          hint: 'Tambahkan panjang minimal 8 karakter & angka',
        ),
      2 => const PasswordStrength(
          score: 2,
          label: 'Cukup',
          hint: 'Tambahkan kombinasi huruf & angka agar lebih kuat',
        ),
      3 => const PasswordStrength(
          score: 3,
          label: 'Kuat',
          hint: 'Bagus! Akunmu terlindungi dengan baik',
        ),
      _ => const PasswordStrength(
          score: 4,
          label: 'Sangat Kuat',
          hint: 'Kombinasi sandi sangat aman',
        ),
    };
  }

  static String mapFirebaseAuthError(String code, {String? fallback}) {
    switch (code) {
      case 'invalid-email':
        return 'Format email tidak valid. Periksa kembali penulisan email Anda.';
      case 'user-not-found':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Email atau kata sandi tidak cocok. Coba periksa lagi atau gunakan Lupa Kata Sandi.';
      case 'wrong-password':
        return 'Kata sandi salah. Silakan coba lagi.';
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Silakan masuk atau reset kata sandi.';
      case 'weak-password':
        return 'Kata sandi terlalu lemah. Gunakan minimal 8 karakter kombinasi huruf & angka.';
      case 'user-disabled':
        return 'Akun ini sedang dinonaktifkan. Hubungi dukungan Rupopi.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Tunggu beberapa menit lalu coba lagi.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Periksa jaringan Anda lalu coba lagi.';
      case 'requires-recent-login':
        return 'Demi keamanan, silakan masukkan kata sandi Anda lagi atau login ulang sebelum melanjutkan.';
      case 'provider-already-linked':
        return 'Akun Google sudah tertaut dengan akun Rupopi ini.';
      case 'credential-already-in-use':
        return 'Akun Google tersebut sudah terdaftar pada akun Rupopi lain.';
      case 'operation-not-allowed':
        return 'Metode login ini belum diaktifkan di Firebase Console.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return 'Jendela Google tertutup sebelum selesai. Coba lagi, atau masuk dengan email.';
      case 'popup-blocked':
        return 'Jendela Google diblokir browser. Izinkan pop-up lalu coba lagi.';
      case 'unauthorized-domain':
        return 'Login Google belum bisa dari alamat ini. Masuk dengan email dulu.';
      default:
        return fallback?.trim().isNotEmpty == true
            ? fallback!
            : 'Terjadi kendala autentikasi ($code). Silakan coba lagi.';
    }
  }
}
