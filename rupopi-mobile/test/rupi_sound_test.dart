import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';

void main() {
  test('suara Rupi tidak pernah sama dua kali berturut-turut', () {
    final random = Random(7);
    final heard = <int>{};
    var last = -1;
    for (var i = 0; i < 400; i++) {
      final next = SoundFeedbackService.nextRupi(last, 4, random);
      expect(next, isNot(last));
      expect(next, inInclusiveRange(0, 3));
      heard.add(last = next);
    }
    expect(heard, hasLength(4));
    expect(SoundFeedbackService.nextRupi(0, 1, random), 0);
  });

  test('berkas suaranya ikut di aplikasi', () {
    for (var i = 1; i <= 4; i++) {
      expect(File('assets/sounds/rupi_$i.wav').existsSync(), isTrue);
    }
  });
}
