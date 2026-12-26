import 'dart:convert';
import 'dart:io';

/// طلب GET واحد. بيرجع النص أو null. مستحيل يرمي استثناء.
Future<String?> httpGetText(String url,
    {Duration timeout = const Duration(seconds: 6)}) async {
  HttpClient? client;
  try {
    client = HttpClient()..connectionTimeout = timeout;
    final req = await client.getUrl(Uri.parse(url)).timeout(timeout);
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final res = await req.close().timeout(timeout);
    if (res.statusCode != 200) {
      await res.drain<void>();
      return null;
    }
    return await res.transform(utf8.decoder).join().timeout(timeout);
  } catch (_) {
    return null;
  } finally {
    client?.close(force: true);
  }
}
