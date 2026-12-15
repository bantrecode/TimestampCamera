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
  // Labels are matched on diacritic-folded text, so "Số thứ tự" is "SO THU TU".
  static final _serialLabel = RegExp(
    r'(?:\bS\s*[/\\.]?\s*N\b|\bSERIAL(?:\s*(?:NO|NUMBER|NUM|#))?\b|\bSER\.?\s*NO\b|\bSO\s*THU\s*TU\b|\bSO\s*SE?RI(?:AL)?\b|\bSERI\b)\s*[:：#.\-]?\s*(.*)$',
    caseSensitive: false,
  );
  // Preferred: an explicit model name ("Model", "Mẫu sản phẩm").
  static final _modelLabel = RegExp(
    r'(?:\bMODEL(?:\s*(?:NO|NAME|NUMBER|#))?\b|\bMAU\s*SAN\s*PHAM\b|\bMAU\s*MA\b|\bKIEU\b|\bTYPE\b)\s*[:：#.\-]?\s*(.*)$',
    caseSensitive: false,
  );
  // Fallback: part / product code ("P/N", "Mã sản phẩm").
  static final _partLabel = RegExp(
    r'(?:\bP\s*[/\\]\s*N\b|\bPART\s*(?:NO|NUMBER)\b|\bMA\s*SAN\s*PHAM\b|\bMA\s*HANG\b|\bMA\s*SP\b)\s*[:：#.\-]?\s*(.*)$',
    caseSensitive: false,
  );

  static DeviceInfo parse(String text, {bool guessBareModel = true}) {
    final lines = [
      for (final l in _fold(text).split(RegExp(r'[\r\n]+')))
        if (l.trim().isNotEmpty) l.trim(),
    ];
    final serial = _labelled(lines, _serialLabel, _cleanToken);
    final mac = _mac(lines);
    var model = _labelled(lines, _modelLabel, _cleanModel);
    if (model.isEmpty) model = _labelled(lines, _partLabel, _cleanModel);
    if (model.isEmpty && guessBareModel) {
      model = _bareModel(lines, {serial, mac});
    }
    return DeviceInfo(serial: serial, mac: mac, model: model);
  }

  static final Map<String, String> _foldMap = () {
    const groups = {
      'a': 'àáảãạăằắẳẵặâầấẩẫậ',
      'e': 'èéẻẽẹêềếểễệ',
      'i': 'ìíỉĩị',
      'o': 'òóỏõọôồốổỗộơờớởỡợ',
      'u': 'ùúủũụưừứửữự',
      'y': 'ỳýỷỹỵ',
      'd': 'đ',
    };
    final m = <String, String>{};
    groups.forEach((base, chars) {
      for (final c in chars.split('')) {
        m[c] = base;
        m[c.toUpperCase()] = base.toUpperCase();
      }
    });
    return m;
  }();

  /// Strips Vietnamese diacritics (same length per character, case kept).
  static String _fold(String s) =>
      s.split('').map((c) => _foldMap[c] ?? c).join();

  /// A line holding only one model-looking token (letters and digits, e.g.
  /// `DCD806N`), used when the label has no "Model" caption at all.
  static String _bareModel(List<String> lines, Set<String> skip) {
    final re = RegExp(r'^[A-Z0-9][A-Z0-9\-_/.]{3,23}$');
    for (final l in lines) {
      final t = l.trim();
      if (!re.hasMatch(t) || skip.contains(t)) continue;
      if (!RegExp(r'[A-Z]').hasMatch(t) || !RegExp(r'[0-9]').hasMatch(t)) {
        continue;
      }
      if (_firstMac(t).isNotEmpty) continue;
      return t;
    }
    return '';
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
      final labelled = parse(code, guessBareModel: false);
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

  static const _tagNames = {
    'E': 'LAN', 'ETH': 'LAN', 'ETHERNET': 'LAN', 'LAN': 'LAN',
    'W': 'Wi-Fi', 'WIFI': 'Wi-Fi', 'WLAN': 'Wi-Fi', 'WL': 'Wi-Fi',
    'B': 'BT', 'BT': 'BT', 'BLUETOOTH': 'BT',
  };

  /// All MACs on a line with the interface tag written before each one
  /// ("MAC-E 58:18:..." -> LAN, "MAC-W" -> Wi-Fi, "MAC-B" -> BT).
  static List<({String tag, String mac})> _macsInLine(String line) {
    var s = line;
    if (!_macStrict.hasMatch(s)) {
      s = s.replaceAllMapped(
        RegExp(r'[0-9A-FOo]{2}(?:[:\-.][0-9A-FOo]{2}){5}|[0-9A-FOo]{12}'),
        (m) => m[0]!.replaceAll(RegExp('[Oo]'), '0'),
      );
    }
    final out = <({String tag, String mac})>[];
    var from = 0;
    for (final m in _macStrict.allMatches(s)) {
      final mac = normalizeMac(m.group(1)!);
      if (mac.isEmpty) continue;
      final prefix = s.substring(from, m.start);
      from = m.end;
      final t = RegExp(r'(?:MAC)?[\s\-_/:.]*([A-Za-z]{1,9})[\s\-_:.]*$', caseSensitive: false)
          .firstMatch(prefix.toUpperCase().endsWith('MAC') ? '${prefix}X' : prefix);
      var tag = '';
      if (t != null) {
        final w = t.group(1)!.toUpperCase();
        if (w != 'MAC' && w != 'X') tag = _tagNames[w] ?? '';
      }
      out.add((tag: tag, mac: mac));
    }
    return out;
  }

  /// Every MAC on the label. One MAC is returned bare; several come one per
  /// line as "LAN: 58:18:..." so the interface is not lost.
  static String _mac(List<String> lines) {
    final found = <({String tag, String mac})>[];
    for (final l in lines) {
      // A pure-hex serial on an S/N line must not be mistaken for a MAC.
      if (_serialLabel.hasMatch(l) && !RegExp(r'\bMAC', caseSensitive: false).hasMatch(l)) {
        continue;
      }
      for (final m in _macsInLine(l)) {
        if (!found.any((f) => f.mac == m.mac)) found.add(m);
      }
    }
    if (found.isEmpty) return '';
    if (found.length == 1) return found.first.mac;
    return found.map((f) => f.tag.isEmpty ? f.mac : '${f.tag}: ${f.mac}').join('\n');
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
