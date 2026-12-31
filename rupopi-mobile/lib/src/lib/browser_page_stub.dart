/// Memuat ulang halaman. Di luar web tidak ada halaman yang perlu dimuat ulang.
void reloadPage() {}

/// Benar kalau versi web dibuka dari ikon di layar utama, bukan dari browser.
bool get isInstalledWebApp => false;

/// Benar kalau versi web bisa dipasang ke layar utama.
bool get canInstallWebApp => false;

/// Memasang versi web ke layar utama.
void installWebApp() {}

/// Informasi browser. Kosong di luar platform web.
String get browserUserAgent => '';
String get browserPlatform => '';
int get browserMaxTouchPoints => 0;
