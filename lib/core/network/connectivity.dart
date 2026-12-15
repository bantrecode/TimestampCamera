import 'dart:async';
import 'dart:io';

/// Cheap "can we reach the AI service?" probe. A DNS lookup with a short
/// timeout: no extra plugin and nothing is sent. Real calls still handle
/// failures themselves, this only avoids long waits when clearly offline.
class Connectivity {
  const Connectivity._();

  static Future<bool> isOnline({String host = 'generativelanguage.googleapis.com'}) async {
    try {
      final r = await InternetAddress.lookup(host).timeout(const Duration(seconds: 3));
      return r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
