export 'beta_api_client_io.dart'
    if (dart.library.js_interop) 'beta_api_client_web.dart';

class BetaApiResponse {
  const BetaApiResponse({
    required this.statusCode,
    required this.body,
  });

  final int statusCode;
  final Map<String, dynamic> body;

  bool get isOk => statusCode >= 200 && statusCode < 300 && body['ok'] == true;
  String get message =>
      (body['message'] as String?) ??
      'Permintaan belum dapat diproses. Coba lagi sebentar.';
}
