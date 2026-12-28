import 'package:flutter/painting.dart' show Color;

import 'wallet_model.dart';

enum WalletPresetGroup {
  bank('Bank'),
  ewallet('E-wallet'),
  other('Tunai dan lainnya');

  const WalletPresetGroup(this.label);

  final String label;
}

/// Pilihan dompet siap pakai saat pengaturan awal.
///
/// Ini hanya nama dan warna kartu, supaya tidak perlu diketik. Rupopi tidak
/// tersambung ke bank atau e-wallet mana pun.
enum WalletPreset {
  bca('BCA', WalletType.bank, WalletCardTheme.blue),
  bri('BRI', WalletType.bank, WalletCardTheme.violet),
  bni('BNI', WalletType.bank, WalletCardTheme.coral),
  mandiri('Mandiri', WalletType.bank, WalletCardTheme.yellow),
  seabank('SeaBank', WalletType.bank, WalletCardTheme.coral),
  jago('Bank Jago', WalletType.bank, WalletCardTheme.yellow),
  otherBank('Bank lainnya', WalletType.bank, WalletCardTheme.mint),
  gopay('GoPay', WalletType.ewallet, WalletCardTheme.mint),
  dana('DANA', WalletType.ewallet, WalletCardTheme.blue),
  ovo('OVO', WalletType.ewallet, WalletCardTheme.violet),
  shopeepay('ShopeePay', WalletType.ewallet, WalletCardTheme.coral),
  otherEwallet('E-wallet lainnya', WalletType.ewallet, WalletCardTheme.yellow),
  cash('Uang tunai', WalletType.cash, WalletCardTheme.mint),
  custom('Dompet lain', WalletType.cash, WalletCardTheme.violet);

  const WalletPreset(this.label, this.type, this.theme);

  final String label;
  final WalletType type;
  final WalletCardTheme theme;

  Color get color => theme.accentColor;

  /// Namanya harus diketik sendiri.
  bool get needsName => switch (this) {
    otherBank || otherEwallet || custom => true,
    _ => false,
  };

  WalletPresetGroup get group => switch (this) {
    cash || custom => WalletPresetGroup.other,
    _ when type == WalletType.bank => WalletPresetGroup.bank,
    _ => WalletPresetGroup.ewallet,
  };

  /// Pilihan yang disebut di nama sebuah dompet, misalnya "BCA Gaji". Huruf
  /// besarnya harus sama, supaya "Dana Darurat" tidak dikira DANA.
  static WalletPreset? mentionedIn(String walletName) => values
      .where(
        (p) =>
            !p.needsName &&
            RegExp('\\b${p.label}\\b').hasMatch(walletName),
      )
      .firstOrNull;

  static WalletPreset? byName(Object? name) =>
      values.where((p) => p.name == name).firstOrNull;
}
