import 'dart:io';

import 'package:crypto/crypto.dart';

/// SHA-256 of a file, streamed so a 50 MP photo is never fully in memory.
abstract final class FileHash {
  static Future<String> sha256Of(String path) async {
    final digest = await sha256.bind(File(path).openRead()).first;
    return digest.toString();
  }
}
