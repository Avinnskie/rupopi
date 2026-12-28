/// Batas panjang teks di `firestore.rules`. Satu teks yang kepanjangan membuat
/// server menolak seluruh catatannya, jadi dipotong dulu sebelum dikirim.
extension FieldLimits on String {
  String clip(int max) =>
      length <= max ? this : String.fromCharCodes(runes.take(max));
}
