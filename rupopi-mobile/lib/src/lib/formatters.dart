import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class SakuFormatters {
  SakuFormatters._();

  static final NumberFormat _idrWhole = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static final NumberFormat _compactId = NumberFormat.compact(locale: 'id_ID');

  static const List<String> _monthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<String> _monthsLong = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _weekdaysLong = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  /// Formats a calm Indonesian weekday + date string for the Home header
  /// (e.g. "Selasa, 15 Desember").
  static String fullDayDate(DateTime date) {
    final dayName = _weekdaysLong[(date.weekday - 1).clamp(0, 6)];
    final monthName = _monthsLong[(date.month - 1).clamp(0, 11)];
    return '$dayName, ${date.day} $monthName';
  }

  static String rupiah(double amount, {bool withSign = false, bool isPositive = false}) {
    final absFormatted = _idrWhole.format(amount.abs().round());
    if (!withSign) {
      return amount < 0 ? '-$absFormatted' : absFormatted;
    }
    return isPositive ? '+$absFormatted' : '-$absFormatted';
  }

  /// Splits currency into major integer string and subtle decimal/suffix part
  /// matching the visual hero balance styling (e.g. "Rp 23.700" + ".000").
  static ({String major, String minor}) splitHeroRupiah(double amount) {
    final rounded = amount.round();
    final isNeg = rounded < 0;
    final absVal = rounded.abs();
    final formatted = NumberFormat('#,##0', 'id_ID').format(absVal);
    final prefix = isNeg ? '-Rp ' : 'Rp ';
    final lastDot = formatted.lastIndexOf('.');
    if (lastDot != -1 && absVal >= 1000) {
      return (
        major: '$prefix${formatted.substring(0, lastDot)}',
        minor: formatted.substring(lastDot),
      );
    }
    return (major: '$prefix$formatted', minor: ',00');
  }

  static String compactRupiah(double amount) {
    final absVal = amount.abs();
    final prefix = amount < 0 ? '-Rp ' : 'Rp ';
    if (absVal >= 1000000000) {
      return '$prefix${(absVal / 1000000000).toStringAsFixed(1)}M';
    }
    if (absVal >= 1000000) {
      return '$prefix${(absVal / 1000000).toStringAsFixed(1)}jt';
    }
    if (absVal >= 1000) {
      return '$prefix${(absVal / 1000).toStringAsFixed(0)}rb';
    }
    return '$prefix${_compactId.format(absVal)}';
  }

  /// Angka sumbu grafik, misalnya "1,5jt" atau "500rb".
  static String axisRupiah(double amount) {
    final value = amount.abs();
    final (scaled, unit) = switch (value) {
      >= 1000000000 => (value / 1000000000, 'M'),
      >= 1000000 => (value / 1000000, 'jt'),
      >= 1000 => (value / 1000, 'rb'),
      _ => (value, ''),
    };
    final text = scaled
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '')
        .replaceFirst('.', ',');
    return '${amount < 0 ? '-' : ''}$text$unit';
  }

  static String shortDate(DateTime date) {
    final month = _monthsShort[(date.month - 1).clamp(0, 11)];
    return '${date.day} $month ${date.year}';
  }

  static String clock(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';

  static String relativeDay(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;

    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');

    if (diff == 0) return 'Hari ini, $hh:$mm';
    if (diff == 1) return 'Kemarin, $hh:$mm';
    final month = _monthsShort[(date.month - 1).clamp(0, 11)];
    return '${date.day} $month, $hh:$mm';
  }

  /// Minimal timestamp for compact Beranda transaction rows (e.g. "09.15",
  /// "Kemarin", or "14 Des").
  static String compactTimeOrDay(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;

    if (diff == 0) {
      final hh = date.hour.toString().padLeft(2, '0');
      final mm = date.minute.toString().padLeft(2, '0');
      return '$hh.$mm';
    }
    if (diff == 1) return 'Kemarin';
    final month = _monthsShort[(date.month - 1).clamp(0, 11)];
    return '${date.day} $month';
  }

  static String monthLabel(DateTime date) {
    return '${_monthsShort[(date.month - 1).clamp(0, 11)]} ${date.year}';
  }

  static String monthLongName(int month) =>
      _monthsLong[(month - 1).clamp(0, 11)];

  /// Nama bulan lengkap, misalnya "Desember 2026".
  static String monthLongLabel(DateTime date) =>
      '${monthLongName(date.month)} ${date.year}';

  /// Tanggal tanpa tahun, misalnya "14 Des".
  static String dayMonth(DateTime date) =>
      '${date.day} ${monthShortName(date.month)}';

  static String monthShortName(int month) {
    return _monthsShort[(month - 1).clamp(0, 11)];
  }

  /// Pengganti nominal yang sedang disembunyikan. Dipakai dengan gaya huruf
  /// yang sama dengan nominalnya, jadi "Rp"-nya tidak bergeser.
  static const hiddenRupiah = 'Rp ••••••';

  static String monthKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}';
  }

  /// Groups raw numeric digits with Indonesian thousand separator dots
  /// (e.g. "5000000" -> "5.000.000").
  static String formatDigitsWithDots(String digits) {
    if (digits.length <= 3) return digits;
    final buf = StringBuffer();
    final firstGroup = digits.length % 3;
    if (firstGroup > 0) {
      buf.write(digits.substring(0, firstGroup));
      if (digits.length > firstGroup) buf.write('.');
    }
    for (var i = firstGroup; i < digits.length; i += 3) {
      if (i > firstGroup) buf.write('.');
      buf.write(digits.substring(i, i + 3));
    }
    return buf.toString();
  }

  /// Formats a numeric amount into plain Indonesian dotted format without "Rp"
  /// prefix for pre-filling editable currency text fields (e.g. "5.000.000").
  static String formatPlainNumber(num value) {
    final rounded = value.round();
    final isNeg = rounded < 0;
    final grouped = formatDigitsWithDots(rounded.abs().toString());
    return isNeg ? '-$grouped' : grouped;
  }

  /// Formats numeric tokens inside a calculator expression while keeping
  /// operators intact (e.g. "50000+25000" -> "50.000+25.000").
  static String formatCalculatorExpression(String expression) {
    return expression.replaceAllMapped(
      RegExp(r'\d+'),
      (m) => formatDigitsWithDots(m.group(0)!),
    );
  }

  /// Parses an Indonesian formatted currency input string back into a double
  /// (e.g. "5.000.000" -> 5000000.0, "-50.999" -> -50999.0).
  static double parseRupiahInput(
    String raw, {
    bool allowNegative = false,
    double fallback = 0,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return fallback;
    final isNeg = allowNegative && trimmed.startsWith('-');
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return fallback;
    final parsed = double.tryParse(digits);
    if (parsed == null) return fallback;
    return isNeg ? -parsed : parsed;
  }
}

/// Live [TextInputFormatter] that automatically formats Rupiah nominal inputs
/// with Indonesian thousand separator dots (e.g. 5000000 -> 5.000.000) while
/// preserving natural cursor placement and Backspace behavior.
class RupiahInputFormatter extends TextInputFormatter {
  const RupiahInputFormatter({
    this.allowNegative = false,
    this.maxDigits = 15,
  });

  final bool allowNegative;
  final int maxDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var rawText = newValue.text;
    var selectionEnd = newValue.selection.end.clamp(0, rawText.length);

    // If Backspace deleted a separator dot (e.g. "15.|000"), also delete the
    // digit right before that dot so Backspace never feels stuck.
    if (oldValue.text.length == rawText.length + 1 &&
        oldValue.selection.isCollapsed &&
        newValue.selection.isCollapsed &&
        oldValue.selection.end == newValue.selection.end + 1) {
      final deletedIdx = newValue.selection.end;
      if (deletedIdx > 0 &&
          deletedIdx < oldValue.text.length &&
          oldValue.text[deletedIdx] == '.') {
        rawText = rawText.substring(0, deletedIdx - 1) +
            rawText.substring(deletedIdx);
        selectionEnd = (deletedIdx - 1).clamp(0, rawText.length);
      }
    }

    final isNegative = allowNegative && rawText.trimLeft().startsWith('-');

    var minusBeforeCursor = false;
    var seenMinus = false;
    final digitsBuffer = StringBuffer();
    var cursorDigitIndex = 0;

    for (var i = 0; i < rawText.length; i++) {
      final ch = rawText[i];
      if (ch == '-' && isNegative && !seenMinus) {
        seenMinus = true;
        if (i < selectionEnd) minusBeforeCursor = true;
        continue;
      }
      final code = ch.codeUnitAt(0);
      if (code >= 48 && code <= 57) {
        if (digitsBuffer.length >= maxDigits) continue;
        digitsBuffer.write(ch);
        if (i < selectionEnd) cursorDigitIndex++;
      }
    }

    var digits = digitsBuffer.toString();
    if (digits.length > 1) {
      final trimmed = digits.replaceFirst(RegExp(r'^0+'), '');
      final normalized = trimmed.isEmpty ? '0' : trimmed;
      final removedZeros = digits.length - normalized.length;
      digits = normalized;
      cursorDigitIndex =
          (cursorDigitIndex - removedZeros).clamp(0, digits.length);
    }

    if (digits.isEmpty) {
      if (isNegative) {
        return const TextEditingValue(
          text: '-',
          selection: TextSelection.collapsed(offset: 1),
        );
      }
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final formattedDigits = SakuFormatters.formatDigitsWithDots(digits);
    final formatted = isNegative ? '-$formattedDigits' : formattedDigits;

    final targetSignificant = (minusBeforeCursor ? 1 : 0) + cursorDigitIndex;
    var seen = 0;
    var newOffset = 0;
    while (newOffset < formatted.length && seen < targetSignificant) {
      if (formatted[newOffset] != '.') seen++;
      newOffset++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: newOffset),
    );
  }
}
