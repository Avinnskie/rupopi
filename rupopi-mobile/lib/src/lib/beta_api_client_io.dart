import 'dart:convert';
import 'dart:io';

import 'beta_api_client.dart';

Future<BetaApiResponse> postBetaApi(
  Uri url,
  Map<String, dynamic> payload,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final request = await client.postUrl(url);
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(payload));
    final response = await request.close().timeout(const Duration(seconds: 15));
    final text = await response.transform(utf8.decoder).join();
    Map<String, dynamic> decoded = const {};
    try {
      final raw = jsonDecode(text);
      if (raw is Map<String, dynamic>) decoded = raw;
    } catch (_) {}
    return BetaApiResponse(statusCode: response.statusCode, body: decoded);
  } finally {
    client.close(force: true);
  }
}
