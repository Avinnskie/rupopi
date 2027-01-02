import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// PIN yang sudah diacak. Angka aslinya tidak pernah disimpan: yang tersimpan
/// hanya garam acak dan hasil PBKDF2-HMAC-SHA256.
class PinSecret {
  const PinSecret._({
    required this.salt,
    required this.hash,
    required this.iterations,
  });

  factory PinSecret.create(
    String pin, {
    int iterations = defaultIterations,
    Random? random,
  }) {
    final rng = random ?? Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => rng.nextInt(256)),
    );
    return PinSecret._(
      salt: salt,
      hash: _derive(pin, salt, iterations),
      iterations: iterations,
    );
  }

  static const int pinLength = 6;
  static const int defaultIterations = 100000;

  final Uint8List salt;
  final Uint8List hash;
  final int iterations;

  bool matches(String pin) {
    final candidate = _derive(pin, salt, iterations);
    if (candidate.length != hash.length) return false;
    var diff = 0;
    for (var i = 0; i < hash.length; i++) {
      diff |= candidate[i] ^ hash[i];
    }
    return diff == 0;
  }

  String encode() =>
      '$iterations.${base64Encode(salt)}.${base64Encode(hash)}';

  static PinSecret? decode(String? raw) {
    if (raw == null) return null;
    final parts = raw.split('.');
    if (parts.length != 3) return null;
    try {
      final iterations = int.parse(parts[0]);
      final salt = base64Decode(parts[1]);
      final hash = base64Decode(parts[2]);
      if (iterations < 1 || salt.isEmpty || hash.length != 32) return null;
      return PinSecret._(salt: salt, hash: hash, iterations: iterations);
    } on FormatException {
      return null;
    }
  }

  /// PIN seperti 111111, 123456, atau 121212 ditolak karena paling sering
  /// dicoba orang lain lebih dulu.
  static bool isEasyToGuess(String pin) {
    final d = pin.codeUnits;
    if (d.length < 2) return true;
    final step = d[1] - d[0];
    var sameStep = true;
    for (var i = 1; i < d.length; i++) {
      if (d[i] - d[i - 1] != step) sameStep = false;
    }
    if (sameStep && step.abs() <= 1) return true;
    for (final size in const [2, 3]) {
      if (d.length % size != 0) continue;
      final head = pin.substring(0, size);
      if (head * (d.length ~/ size) == pin) return true;
    }
    return false;
  }

  /// PBKDF2 satu blok (32 byte).
  static Uint8List _derive(String pin, Uint8List salt, int iterations) {
    final mac = Hmac(sha256, utf8.encode(pin));
    var u = Uint8List.fromList(mac.convert([...salt, 0, 0, 0, 1]).bytes);
    final out = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i++) {
      u = Uint8List.fromList(mac.convert(u).bytes);
      for (var j = 0; j < out.length; j++) {
        out[j] ^= u[j];
      }
    }
    return out;
  }
}
