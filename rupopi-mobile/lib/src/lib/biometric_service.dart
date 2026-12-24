import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

enum BiometricKind { none, fingerprint, faceId, touchId }

extension BiometricKindX on BiometricKind {
  bool get isAvailable => this != BiometricKind.none;

  /// Android tidak memberi tahu apakah sensornya sidik jari atau wajah.
  String get label => switch (this) {
        BiometricKind.faceId => 'Face ID',
        BiometricKind.touchId => 'Touch ID',
        _ => 'Sidik jari atau wajah',
      };

  /// Untuk dipakai di tengah kalimat.
  String get inSentence =>
      this == BiometricKind.fingerprint ? 'sidik jari atau wajah' : label;
}

enum BiometricResult { success, cancelled, lockedOut, unavailable }

/// Pembungkus `local_auth`, supaya aturan kunci bisa diuji tanpa sensor asli.
class BiometricService {
  const BiometricService();

  Future<BiometricKind> availableKind() async {
    try {
      final kinds = await LocalAuthentication().getAvailableBiometrics();
      if (kinds.isEmpty) return BiometricKind.none;
      if (defaultTargetPlatform == TargetPlatform.android) {
        return BiometricKind.fingerprint;
      }
      return kinds.contains(BiometricType.face)
          ? BiometricKind.faceId
          : BiometricKind.touchId;
    } catch (_) {
      // Termasuk platform tanpa sensor dan lingkungan tes.
      return BiometricKind.none;
    }
  }

  Future<BiometricResult> authenticate({required String reason}) async {
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: reason,
        biometricOnly: true,
        sensitiveTransaction: false,
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'Buka Rupopi',
            signInHint: '',
            cancelButton: 'Pakai PIN',
          ),
          IOSAuthMessages(localizedFallbackTitle: 'Pakai PIN'),
        ],
      );
      return ok ? BiometricResult.success : BiometricResult.cancelled;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout =>
          BiometricResult.lockedOut,
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.noCredentialsSet =>
          BiometricResult.unavailable,
        _ => BiometricResult.cancelled,
      };
    } catch (_) {
      return BiometricResult.unavailable;
    }
  }
}
