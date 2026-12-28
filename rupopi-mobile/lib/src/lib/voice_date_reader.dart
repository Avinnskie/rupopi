import 'voice_number_reader.dart';
import 'voice_words.dart';

/// Kapan transaksinya terjadi menurut kalimatnya. [date] kosong berarti
/// sekarang.
class SpokenDate {
  const SpokenDate({this.date, this.used = const {}});

  final DateTime? date;

  /// Urutan kata yang sudah terpakai, supaya tidak ikut jadi judul.
  final Set<int> used;
}

/// Membaca "kemarin sore", "tadi pagi", "tanggal dua puluh", "senin kemarin",
/// "tiga hari yang lalu", dan sejenisnya.
class SpokenDateReader {
  SpokenDateReader(this.words, this.now) : _numbers = SpokenNumberReader(words);

  final List<VoiceWord> words;
  final DateTime now;
  final SpokenNumberReader _numbers;

  static const _months = {
    'januari': 1, 'jan': 1, 'februari': 2, 'pebruari': 2, 'feb': 2, //
    'maret': 3, 'april': 4, 'mei': 5, 'juni': 6, 'juli': 7, 'agustus': 8, //
    'september': 9, 'oktober': 10, 'november': 11, 'nopember': 11, //
    'desember': 12,
  };

  static const _weekdays = {
    'senin': 1, 'selasa': 2, 'rabu': 3, 'kamis': 4, 'jumat': 5, //
    "jum'at": 5, 'sabtu': 6, 'minggu': 7, 'ahad': 7,
  };

  static const _partsOfDay = {
    'pagi': (8, 0), 'siang': (12, 30), 'sore': (16, 30), //
    'petang': (17, 30), 'malam': (19, 30), 'malem': (19, 30), //
    'subuh': (5, 0),
  };

  static const _ago = {'lalu', 'kemarin', 'kemaren', 'kmrn'};
  static const _yesterday = {'kemarin', 'kemaren', 'kmrn', 'kmarin'};

  String _at(int i) => i >= 0 && i < words.length ? words[i].key : '';

  SpokenDate read() {
    final used = <int>{};
    DateTime? day;
    (int, int)? time;
    final today = DateTime(now.year, now.month, now.day);

    void take(int from, int to) {
      for (var i = from; i < to; i++) {
        used.add(i);
      }
    }

    DateTime back(int days) => DateTime(now.year, now.month, now.day - days);

    for (var i = 0; i < words.length; i++) {
      if (used.contains(i)) continue;
      final word = _at(i);
      final next = _at(i + 1);

      if (word == 'jam' || word == 'pukul') {
        final clock = _clock(i);
        if (clock != null) {
          time = clock.$1;
          take(i, clock.$2);
        }
        continue;
      }

      if (word == 'tadi') {
        used.add(i);
        final part = _partsOfDay[next];
        if (part != null) {
          time ??= part;
          used.add(i + 1);
          final isNight = next == 'malam' || next == 'malem';
          if (isNight && now.hour < 21) day ??= back(1);
        }
        continue;
      }
      if (word == 'barusan' || word == 'hari' && next == 'ini') {
        take(i, i + (word == 'hari' ? 2 : 1));
        day ??= today;
        continue;
      }
      if (word == 'semalam' || word == 'semalem') {
        used.add(i);
        day ??= back(1);
        time ??= (19, 30);
        continue;
      }

      if (_yesterday.contains(word)) {
        used.add(i);
        if (next == 'lusa') {
          used.add(i + 1);
          day ??= back(2);
        } else {
          day ??= back(1);
        }
        final part = _partsOfDay[_at(i + (next == 'lusa' ? 2 : 1))];
        if (part != null) {
          time ??= part;
          used.add(i + (next == 'lusa' ? 2 : 1));
        }
        continue;
      }
      if (word == 'lusa' && _yesterday.contains(next)) {
        take(i, i + 2);
        day ??= back(2);
        continue;
      }

      // "minggu lalu", "bulan kemarin", "seminggu yang lalu"
      if (word == 'seminggu' || word == 'sebulan') {
        final end = _agoEnd(i + 1);
        if (end != null) {
          day ??= word == 'seminggu' ? back(7) : _monthsBack(1);
          take(i, end);
          continue;
        }
      }
      if ((word == 'minggu' || word == 'bulan') &&
          _ago.contains(next) &&
          _at(i - 1) != 'hari') {
        day ??= word == 'minggu' ? back(7) : _monthsBack(1);
        take(i, i + 2);
        continue;
      }

      // "tiga hari yang lalu", "2 minggu lalu"
      final count = _numbers.smallNumberAt(i);
      if (count != null) {
        final unit = _at(count.$2);
        final end = _agoEnd(count.$2 + 1);
        if (end != null && const {'hari', 'minggu', 'bulan'}.contains(unit)) {
          day ??= switch (unit) {
            'hari' => back(count.$1),
            'minggu' => back(count.$1 * 7),
            _ => _monthsBack(count.$1),
          };
          take(i, end);
          continue;
        }
      }

      final saysDate =
          word == 'tanggal' || word == 'tgl' || word == 'tangga' && i == 0;
      if (saysDate || _months.containsKey(unitAfter(i))) {
        final start = saysDate ? i + 1 : i;
        final date = _calendarDate(start);
        if (date != null) {
          day ??= date.$1;
          take(i, date.$2);
          continue;
        }
      }

      final weekday = _weekdays[word];
      if (weekday != null) {
        final hasDay = _at(i - 1) == 'hari';
        final isPast = _ago.contains(next) || next == 'tadi';
        final part = _partsOfDay[next];
        if (hasDay || isPast || part != null || (i == 0 && word != 'minggu')) {
          var days = (now.weekday - weekday) % 7;
          if (days == 0 && isPast) days = 7;
          day ??= back(days);
          take(hasDay ? i - 1 : i, i + 1);
          if (isPast) used.add(i + 1);
          if (part != null) {
            time ??= part;
            used.add(i + 1);
          }
        }
      }
    }

    if (day == null && time == null) return SpokenDate(used: used);
    final (hour, minute) = time ?? (now.hour, now.minute);
    final base = day ?? today;
    final when = DateTime(base.year, base.month, base.day, hour, minute);
    // Yang belum terjadi tidak mungkin sudah dibayar.
    if (!when.isBefore(now)) return SpokenDate(used: used);
    return SpokenDate(date: when, used: used);
  }

  /// Nama bulan sesudah angka yang mulai di [i], untuk "24 desember".
  String unitAfter(int i) {
    final number = _numbers.smallNumberAt(i);
    return number == null ? '' : _at(number.$2);
  }

  int? _agoEnd(int i) {
    if (_ago.contains(_at(i))) return i + 1;
    final isYang = _at(i) == 'yang' || _at(i) == 'yg';
    return isYang && _ago.contains(_at(i + 1)) ? i + 2 : null;
  }

  DateTime _monthsBack(int months) {
    final first = DateTime(now.year, now.month - months);
    final last = DateTime(first.year, first.month + 1, 0).day;
    return DateTime(first.year, first.month, now.day > last ? last : now.day);
  }

  (DateTime, int)? _calendarDate(int i) {
    final number = _numbers.smallNumberAt(i);
    if (number == null || number.$1 > 31) return null;
    var end = number.$2;
    var month = now.month;
    var year = now.year;
    var isExact = false;

    if (_months.containsKey(_at(end))) {
      month = _months[_at(end)]!;
      end++;
      final spokenYear = int.tryParse(_at(end));
      if (spokenYear != null && spokenYear > 2000 && spokenYear < 2100) {
        year = spokenYear;
        isExact = true;
        end++;
      }
      if (!isExact && DateTime(year, month, number.$1).isAfter(now)) year--;
      isExact = true;
    } else if (_at(end) == 'bulan' && _ago.contains(_at(end + 1))) {
      month--;
      end += 2;
      isExact = true;
    } else if (_at(end) == 'bulan' && _at(end + 1) == 'ini') {
      end += 2;
    }
    if (!isExact && number.$1 > now.day) month--;

    final date = DateTime(year, month, number.$1);
    // "31 Februari" tidak ada.
    return date.day == number.$1 ? (date, end) : null;
  }

  ((int, int), int)? _clock(int i) {
    var at = i + 1;
    var half = false;
    if (_at(at) == 'setengah') {
      half = true;
      at++;
    }
    int hour;
    var minute = 0;
    final written = RegExp(r'^(\d{1,2})[.,:](\d{2})$').firstMatch(_at(at));
    if (written != null) {
      hour = int.parse(written[1]!);
      minute = int.parse(written[2]!);
      at++;
    } else {
      final number = _numbers.smallNumberAt(at);
      if (number == null) return null;
      hour = number.$1;
      at = number.$2;
    }
    if (hour > 24 || minute > 59) return null;
    if (half) {
      hour--;
      minute = 30;
    }
    final part = _at(at);
    if (_partsOfDay.containsKey(part)) {
      at++;
      final isEvening = part != 'pagi' && part != 'subuh';
      if (isEvening && hour < 11 && !(part == 'siang' && hour > 9)) hour += 12;
    } else if (hour < 12 && _hasPassedTwice(hour)) {
      // "jam tujuh" yang diucapkan malam hari berarti jam 19.
      hour += 12;
    }
    return ((hour % 24, minute), at);
  }

  bool _hasPassedTwice(int hour) => now.hour >= hour + 12 && hour > 0;
}
