import '../data/notification_model.dart';

/// Kalimat pengingat mencatat.
///
/// Dijadwalkan beberapa hari sebelumnya, jadi tidak boleh menyebut angka atau
/// keadaan yang bisa berubah sebelum notifikasinya muncul. Nadanya mengajak,
/// bukan menyalahkan yang sempat berhenti.
class ReminderCopy {
  ReminderCopy._();

  static const _morning = [
    (
      'Selamat pagi',
      'Lihat dulu berapa yang aman dipakai hari ini sebelum mulai jajan.',
    ),
    (
      'Sudah sarapan?',
      'Sebut saja ke Rupi, misalnya "bubur 10 ribu". Langsung tercatat.',
    ),
    (
      'Mulai hari dengan tenang',
      'Cek sebentar sisa uangmu dan tagihan yang sudah dekat.',
    ),
  ];

  static const _lunch = [
    (
      'Makan siang apa hari ini?',
      'Catat selagi ingat. Cukup sebut menu dan harganya.',
    ),
    (
      'Jeda sebentar',
      'Dari pagi sudah keluar uang untuk apa saja? Sepuluh detik cukup.',
    ),
    (
      'Habis makan, langsung catat',
      'Contohnya "nasi padang 22 ribu". Rupi yang urus sisanya.',
    ),
  ];

  static const _afterWork = [
    (
      'Kalau sudah sampai rumah',
      'Ongkos, parkir, atau kopi sore hari ini sudah dicatat?',
    ),
    (
      'Hari kerja beres',
      'Catat pengeluaran yang tersisa sekarang, malamnya tinggal istirahat.',
    ),
    (
      'Sebelum lupa',
      'Ada jajan atau ongkos sore ini? Sebut saja sekaligus dalam satu kalimat.',
    ),
  ];

  static const _weekendAfternoon = [
    (
      'Sore akhir pekan',
      'Habis jalan-jalan? Catat pengeluarannya selagi masih ingat.',
    ),
    (
      'Biar Senin tidak kaget',
      'Catat sebentar uang yang keluar akhir pekan ini.',
    ),
  ];

  /// Untuk hari ketiga dan seterusnya. Yang malas merinci tetap terbantu.
  static const _quieter = [
    (
      'Totalnya saja juga boleh',
      'Tidak perlu rinci. Catat total belanja hari ini dalam satu angka.',
    ),
    (
      'Satu catatan saja hari ini',
      'Pilih pengeluaran terbesar hari ini, sisanya boleh dilewati.',
    ),
  ];

  static const _comeback = [
    (
      'Lanjut dari hari ini saja',
      'Hari yang terlewat tidak perlu dikejar. Mulai lagi dari satu catatan.',
    ),
    (
      'Catatanmu masih tersimpan',
      'Samakan saldonya dengan yang sekarang, lalu lanjut seperti biasa.',
    ),
  ];

  static (String, String) of(ReminderSlot slot, DateTime day) {
    final isWeekend = day.weekday > DateTime.friday;
    return _pick(
      switch (slot) {
        ReminderSlot.morning => _morning,
        ReminderSlot.lunch => _lunch,
        ReminderSlot.afterWork => isWeekend ? _weekendAfternoon : _afterWork,
        ReminderSlot.night => const [
          (
            'Belum ada catatan hari ini',
            'Yuk luangkan 10 detik untuk catat pengeluaran atau pemasukanmu '
                'hari ini di Rupopi.',
          ),
        ],
      },
      day,
    );
  }

  static (String, String) quieter(DateTime day) => _pick(_quieter, day);

  static (String, String) comeback(int index) =>
      _comeback[index % _comeback.length];

  /// Berganti setiap hari, supaya tidak terasa seperti pesan yang sama.
  static (String, String) _pick(List<(String, String)> lines, DateTime day) {
    final dayNumber =
        DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    return lines[dayNumber % lines.length];
  }
}
