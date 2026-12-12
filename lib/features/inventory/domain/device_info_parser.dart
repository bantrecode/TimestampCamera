/// Fields read from a device label (serial, MAC address, model).
class DeviceInfo {
  const DeviceInfo({this.serial = '', this.mac = '', this.model = ''});
  final String serial;
  final String mac;
  final String model;

  bool get isEmpty => serial.isEmpty && mac.isEmpty && model.isEmpty;
}

/// Pulls S/N, MAC and model out of raw OCR text. Pure Dart so it is easy to test.
///
/// Labels are matched case-insensitively and tolerate the usual OCR slips
/// (`S/N`, `SN`, `S.N`, `Serial No`, `MAC ID`, `Model No`, `P/N`...). The value
/// may be on the same line as the label or on the line right after it.
class DeviceInfoParser {
  const DeviceInfoParser._();

  static final _macStrict = RegExp(
    r'(?<![0-9A-Fa-f])([0-9A-Fa-f]{2}([:\-.]?)(?:[0-9A-Fa-f]{2}\2){4}[0-9A-Fa-f]{2})(?![0-9A-Fa-f])',
  );
  static final _macLabel = RegExp(
    r'\bMAC(?:\s*(?:ID|ADDR(?:ESS)?|ADD))?\b\s*[:：#.\-]?\s*(.*)$',
    caseSensitive: false,
  );
  static final _serialLabel = RegExp(
    r'(?:\bS\s*[/\\.]?\s*N\b|\bSERIAL(?:\s*(?:NO|NUMBER|NUM|#))?\b|\bSER\.?\s*NO\b)\s*[:：#.\-]?\s*(.*)$',
    caseSensitive: false,
  );
  static final _modelLabel = RegExp(
    r'(?:\bMODEL(?:\s*(?:NO|NAME|NUMBER|#))?\b|\bP\s*[/\\]\s*N\b|\bPART\s*(?:NO|NUMBER)\b|\bTYPE\b)\s*[:：#.\-]?\s*(.*)$',
    caseSensitive: false,
  );

  static DeviceInfo parse(String text) {
    final lines = [
      for (final l in text.split(RegExp(r'[\r\n]+')))
        if (l.trim().isNotEmpty) l.trim(),
    ];
    return DeviceInfo(
      serial: _labelled(lines, _serialLabel, _cleanToken),
      mac: _mac(lines),
      model: _labelled(lines, _modelLabel, _cleanModel),
    );
  }

  /// Combines OCR output with barcode/QR values. A barcode is machine-read, so
  /// when it yields a serial or MAC it wins over the OCR guess.
  static DeviceInfo withBarcodes(DeviceInfo ocr, List<String> codes) {
    var serial = '';
    var mac = '';
    var model = '';
    for (final raw in codes) {
      final code = raw.trim();
      final asMac = normalizeMac(code);
      if (asMac.isNotEmpty && RegExp(r'^[0-9A-Fa-f:\-.\s]+$').hasMatch(code)) {
        if (mac.isEmpty) mac = asMac;
        continue;
      }
      final labelled = parse(code);
      if (labelled.mac.isNotEmpty && mac.isEmpty) mac = labelled.mac;
      if (labelled.serial.isNotEmpty && serial.isEmpty) {
        serial = labelled.serial;
      }
      if (labelled.model.isNotEmpty && model.isEmpty) model = labelled.model;
      // A bare alphanumeric code is most likely the serial number.
      if (labelled.serial.isEmpty &&
          serial.isEmpty &&
          RegExp(r'^[A-Za-z0-9\-_/.]{6,40}$').hasMatch(code)) {
        serial = code;
      }
    }
    return DeviceInfo(
      serial: serial.isNotEmpty ? serial : ocr.serial,
      mac: mac.isNotEmpty ? mac : ocr.mac,
      model: model.isNotEmpty ? model : ocr.model,
    );
  }

  /// Uppercase, colon separated (`AA:BB:CC:DD:EE:FF`), or '' if [raw] is not a MAC.
  static String normalizeMac(String raw) {
    final hex = raw.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase();
    if (hex.length != 12) return '';
    return [for (var i = 0; i < 12; i += 2) hex.substring(i, i + 2)].join(':');
  }

  static String _mac(List<String> lines) {
    // 1) A MAC-looking token on a line that mentions MAC (or the line after).
    for (var i = 0; i < lines.length; i++) {
      final m = _macLabel.firstMatch(lines[i]);
      if (m == null) continue;
      final tail =
          '${m.group(1) ?? ''} ${i + 1 < lines.length ? lines[i + 1] : ''}';
      final found = _firstMac(tail);
      if (found.isNotEmpty) return found;
    }
    // 2) Any MAC-looking token anywhere.
    return _firstMac(lines.join('\n'));
  }

  static String _firstMac(String s) {
    final m = _macStrict.firstMatch(s);
    if (m != null) return normalizeMac(m.group(1)!);
    // Letter O instead of zero is the commonest OCR slip inside hex.
    final fixed = s.replaceAllMapped(
      RegExp(
        r'[0-9A-FOo]{2}(?:[:\-.][0-9A-FOo]{2}){5}|[0-9A-FOo]{12}',
        caseSensitive: false,
      ),
      (m) => m[0]!.replaceAll(RegExp('[Oo]'), '0'),
    );
    final f = _macStrict.firstMatch(fixed);
    return f == null ? '' : normalizeMac(f.group(1)!);
  }

  static String _labelled(
    List<String> lines,
    RegExp label,
    String Function(String) clean,
  ) {
    for (var i = 0; i < lines.length; i++) {
      final m = label.firstMatch(lines[i]);
      if (m == null) continue;
      var value = clean(m.group(1) ?? '');
      if (value.isEmpty && i + 1 < lines.length) value = clean(lines[i + 1]);
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  /// First whitespace-free token that has at least 4 characters.
  static String _cleanToken(String s) {
    for (final t in s.split(RegExp(r'\s+'))) {
      final v = t.replaceAll(RegExp(r'^[^A-Za-z0-9]+|[^A-Za-z0-9]+$'), '');
      if (v.length >= 4) return v;
    }
    return '';
  }

  /// Models can contain spaces ("DS-2CD 2143"), so keep the rest of the line.
  static String _cleanModel(String s) =>
      s.replaceAll(RegExp(r'^[^A-Za-z0-9]+|[^A-Za-z0-9)]+$'), '').trim();
}
