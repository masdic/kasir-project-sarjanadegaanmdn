class PlatformHttpResponse {
  final int statusCode;
  final String body;
  const PlatformHttpResponse(this.statusCode, this.body);
}

/// Stub HTTP untuk mode Preview Chrome Web (offline-safe tanpa dart:io)
Future<PlatformHttpResponse> sendPlatformHttpRequest({
  required String method,
  required String baseUrl,
  required String apiKey,
  required String path,
  Object? body,
  String? prefer,
}) async {
  return const PlatformHttpResponse(503, '{"message":"Web preview mode"}');
}
