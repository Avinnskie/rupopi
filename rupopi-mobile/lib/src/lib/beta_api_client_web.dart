import 'dart:convert';
import 'dart:js_interop';

import 'beta_api_client.dart';

@JS('fetch')
external JSPromise<_JsResponse> _fetch(JSString url, JSAny init);

extension type _JsResponse._(JSObject _) implements JSObject {
  external int get status;
  external JSPromise<JSString> text();
}

Future<BetaApiResponse> postBetaApi(
  Uri url,
  Map<String, dynamic> payload,
) async {
  final init = <String, Object>{
    'method': 'POST',
    'headers': <String, Object>{'Content-Type': 'application/json'},
    'body': jsonEncode(payload),
  }.jsify();

  final res = await _fetch(url.toString().toJS, init!).toDart;
  final text = (await res.text().toDart).toDart;
  Map<String, dynamic> decoded = const {};
  try {
    final raw = jsonDecode(text);
    if (raw is Map<String, dynamic>) decoded = raw;
  } catch (_) {}
  return BetaApiResponse(statusCode: res.status, body: decoded);
}

Future<BetaApiResponse> getBetaApi(Uri url) async {
  final init = <String, Object>{'method': 'GET'}.jsify();
  final res = await _fetch(url.toString().toJS, init!).toDart;
  final text = (await res.text().toDart).toDart;
  Map<String, dynamic> decoded = const {};
  try {
    final raw = jsonDecode(text);
    if (raw is Map<String, dynamic>) decoded = raw;
  } catch (_) {}
  return BetaApiResponse(statusCode: res.status, body: decoded);
}
