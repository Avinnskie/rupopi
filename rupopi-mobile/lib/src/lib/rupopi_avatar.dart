import 'rupopi_assets.dart';

/// Karakter Rupopi yang bisa dipakai sebagai foto profil.
class RupopiAvatar {
  const RupopiAvatar._(this.name, this.assetPath);

  /// Dibacakan pembaca layar.
  final String name;
  final String assetPath;

  static const _prefix = 'asset:';

  /// Bentuk yang disimpan, menggantikan alamat berkas foto.
  String get path => '$_prefix$assetPath';

  static const all = [
    RupopiAvatar._('Rupi', RupopiAssets.featDompet),
    RupopiAvatar._('Mangkuk', RupopiAssets.catMakan),
    RupopiAvatar._('Pesawat', RupopiAssets.catTravel),
    RupopiAvatar._('Sineas', RupopiAssets.catHiburan),
    RupopiAvatar._('Wisudawan', RupopiAssets.goalEducation),
    RupopiAvatar._('Tas Belanja', RupopiAssets.catBelanja),
    RupopiAvatar._('Rumah', RupopiAssets.goalHome),
    RupopiAvatar._('Tunas', RupopiAssets.featTitipan),
    RupopiAvatar._('Bintang', RupopiAssets.featTargetBaru),
    RupopiAvatar._('Permata', RupopiAssets.goalRing),
  ];

  static bool isCharacter(String? path) => path?.startsWith(_prefix) ?? false;

  static String? assetOf(String? path) =>
      isCharacter(path) ? path!.substring(_prefix.length) : null;

  /// Tempat foto yang sama di folder aplikasi yang sekarang.
  static String photoIn(String documentsPath, String savedPath) =>
      '$documentsPath/rupopi_avatars/${savedPath.split('/').last}';
}
