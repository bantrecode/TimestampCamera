import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// Seconds between the NTP epoch (1900) and the Unix epoch (1970).
const _ntpToUnixSeconds = 2208988800;

/// Pure SNTP math, kept separate so it can be unit tested without a socket.
abstract final class Sntp {
  /// A 48-byte client request (LI=0, VN=3, mode=3) carrying [transmit] so the
  /// reply can be matched and the offset computed.
  static Uint8List buildRequest(DateTime transmit) {
    final b = Uint8List(48);
    b[0] = 0x1B;
    _writeTimestamp(b, 40, transmit);
    return b;
  }

  /// Returns (server time - local time) given the reply and the local
  /// [sent]/[received] instants, using the standard offset formula.
  static Duration? offsetFromReply(Uint8List reply, DateTime sent, DateTime received) {
    if (reply.length < 48) return null;
    final mode = reply[0] & 0x07;
    final stratum = reply[1];
    if (mode != 4 || stratum == 0) return null; // not a server reply / kiss-o'-death
    final t2 = _readTimestamp(reply, 32); // server receive
    final t3 = _readTimestamp(reply, 40); // server transmit
    if (t2 == null || t3 == null) return null;
    final us = ((t2.difference(sent).inMicroseconds) + (t3.difference(received).inMicroseconds)) ~/ 2;
    return Duration(microseconds: us);
  }

  static void _writeTimestamp(Uint8List b, int o, DateTime t) {
    final us = t.toUtc().microsecondsSinceEpoch;
    final seconds = us ~/ 1000000 + _ntpToUnixSeconds;
    final frac = ((us % 1000000) * 4294967296) ~/ 1000000;
    final d = ByteData.sublistView(b);
    d.setUint32(o, seconds & 0xFFFFFFFF);
    d.setUint32(o + 4, frac & 0xFFFFFFFF);
  }

  static DateTime? _readTimestamp(Uint8List b, int o) {
    final d = ByteData.sublistView(b);
    final seconds = d.getUint32(o);
    final frac = d.getUint32(o + 4);
    if (seconds == 0 && frac == 0) return null;
    final us = (seconds - _ntpToUnixSeconds) * 1000000 + (frac * 1000000) ~/ 4294967296;
    return DateTime.fromMicrosecondsSinceEpoch(us, isUtc: true);
  }
}

/// A clock corrected by an NTP offset. The offset is fetched in the background
/// (never inside the shutter path); until then [now] is the device time.
class NtpClock {
  NtpClock({this.hosts = const ['time.google.com', 'pool.ntp.org', 'time.cloudflare.com']});

  final List<String> hosts;
  Duration _offset = Duration.zero;
  DateTime? lastSync;

  Duration get offset => _offset;
  bool get isSynced => lastSync != null;

  DateTime now() => DateTime.now().add(_offset);

  /// Queries the servers in order; returns true when an offset was obtained.
  /// Silent on failure (offline keeps the previous offset or device time).
  Future<bool> sync({Duration timeout = const Duration(seconds: 3)}) async {
    for (final host in hosts) {
      final off = await _query(host, timeout);
      if (off != null) {
        _offset = off;
        lastSync = DateTime.now();
        return true;
      }
    }
    return false;
  }

  /// Forget the correction (used when the user turns NTP off).
  void reset() {
    _offset = Duration.zero;
    lastSync = null;
  }

  Future<Duration?> _query(String host, Duration timeout) async {
    RawDatagramSocket? socket;
    try {
      final addresses = await InternetAddress.lookup(host, type: InternetAddressType.IPv4).timeout(timeout);
      if (addresses.isEmpty) return null;
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      final sent = DateTime.now();
      socket.send(Sntp.buildRequest(sent), addresses.first, 123);
      final completer = Completer<Duration?>();
      final sub = socket.listen((event) {
        if (event != RawSocketEvent.read || completer.isCompleted) return;
        final dg = socket!.receive();
        if (dg == null) return;
        completer.complete(Sntp.offsetFromReply(dg.data, sent, DateTime.now()));
      });
      final result = await completer.future.timeout(timeout, onTimeout: () => null);
      await sub.cancel();
      return result;
    } catch (_) {
      return null;
    } finally {
      socket?.close();
    }
  }
}
