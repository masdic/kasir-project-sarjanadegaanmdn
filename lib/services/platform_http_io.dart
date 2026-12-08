import 'dart:async';
import 'dart:convert';
import 'dart:io';

class PlatformHttpResponse {
  final int statusCode;
  final String body;
  const PlatformHttpResponse(this.statusCode, this.body);
}

Future<PlatformHttpResponse> sendPlatformHttpRequest({
  required String method,
  required String baseUrl,
  required String apiKey,
  required String path,
  Object? body,
  String? prefer,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  try {
    final uri = Uri.parse('$baseUrl$path');
    final req = await client.openUrl(method, uri);
    req.headers.set('apikey', apiKey);
    if (apiKey.startsWith('eyJ')) {
      req.headers.set('Authorization', 'Bearer $apiKey');
    }
    req.headers.set('Content-Type', 'application/json');
    if (prefer != null) {
      req.headers.set('Prefer', prefer);
    }
    if (body != null) {
      req.add(utf8.encode(jsonEncode(body)));
    }
    final res = await req.close().timeout(const Duration(seconds: 8));
    final resBody = await res.transform(utf8.decoder).join();
    return PlatformHttpResponse(res.statusCode, resBody);
  } finally {
    client.close(force: true);
  }
}
