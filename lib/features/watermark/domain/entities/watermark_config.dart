/// Items that can be stamped on a photo.
enum WatermarkField { dateTime, timezone, coordinates, address, altitude, speed, compass, photoIndex, note, project, author }

/// Font choices. Each maps to a native typeface on Android and iOS.
enum WatermarkFont { sans, serif, mono, condensed, rounded, handwriting }

enum WatermarkPosition { topLeft, topRight, bottomLeft, bottomRight, bottomCenter }

enum WatermarkAlign { left, center, right }

/// Where the logo goes. [withText] keeps it above the text block; [tiled]
/// repeats it diagonally across the whole photo (anti-copy "faint" mark).
enum LogoPlacement { withText, topLeft, topRight, bottomLeft, bottomRight, center, tiled }

/// Corner for the mini-map stamped on the photo.
enum MinimapPlacement { topLeft, topRight, bottomLeft, bottomRight }

/// User-editable watermark settings, persisted as JSON.
class WatermarkConfig {
  const WatermarkConfig({
    this.templateId = 'full',
    this.fields = const [
      WatermarkField.dateTime,
      WatermarkField.coordinates,
      WatermarkField.address,
    ],
    this.dateFormatId = 'dmy24',
    this.fontScale = 0.028,
    this.textColor = 0xFFFFFFFF,
    this.backgroundColor = 0x99000000,
    this.opacity = 1.0,
    this.position = WatermarkPosition.bottomLeft,
    this.align = WatermarkAlign.left,
    this.bold = false,
    this.note = '',
    this.projectName = '',
    this.authorName = '',
    this.utcOffsetMinutes,
    this.logoPath = '',
    this.font = WatermarkFont.sans,
    this.marginScale = 1.0,
    this.logoPlacement = LogoPlacement.withText,
    this.logoSize = 0.12,
    this.logoOpacity = 1.0,
    this.minimap = false,
    this.minimapPlacement = MinimapPlacement.topRight,
    this.minimapSize = 0.22,
  });

  factory WatermarkConfig.fromJson(Map<String, dynamic> json) {
    const d = WatermarkConfig();
    T enumOf<T extends Enum>(List<T> values, Object? name, T fallback) {
      for (final v in values) {
        if (v.name == name) return v;
      }
      return fallback;
    }

    final rawFields = json['fields'];
    final fields = rawFields is List
        ? [
            for (final e in rawFields)
              for (final f in WatermarkField.values)
                if (f.name == e) f,
          ]
        : d.fields;
    return WatermarkConfig(
      templateId: (json['templateId'] as String?) ?? d.templateId,
      fields: fields,
      dateFormatId: (json['dateFormatId'] as String?) ?? d.dateFormatId,
      fontScale: ((json['fontScale'] as num?)?.toDouble() ?? d.fontScale).clamp(0.01, 0.08),
      textColor: (json['textColor'] as num?)?.toInt() ?? d.textColor,
      backgroundColor: (json['backgroundColor'] as num?)?.toInt() ?? d.backgroundColor,
      opacity: ((json['opacity'] as num?)?.toDouble() ?? d.opacity).clamp(0.0, 1.0),
      position: enumOf(WatermarkPosition.values, json['position'], d.position),
      align: enumOf(WatermarkAlign.values, json['align'], d.align),
      bold: (json['bold'] as bool?) ?? d.bold,
      note: (json['note'] as String?) ?? '',
      projectName: (json['projectName'] as String?) ?? '',
      authorName: (json['authorName'] as String?) ?? '',
      utcOffsetMinutes: (json['utcOffsetMinutes'] as num?)?.toInt(),
      logoPath: (json['logoPath'] as String?) ?? '',
      font: enumOf(WatermarkFont.values, json['font'], d.font),
      marginScale: ((json['marginScale'] as num?)?.toDouble() ?? d.marginScale).clamp(0.0, 4.0),
      logoPlacement: enumOf(LogoPlacement.values, json['logoPlacement'], d.logoPlacement),
      logoSize: ((json['logoSize'] as num?)?.toDouble() ?? d.logoSize).clamp(0.03, 0.8),
      logoOpacity: ((json['logoOpacity'] as num?)?.toDouble() ?? d.logoOpacity).clamp(0.02, 1.0),
      minimap: (json['minimap'] as bool?) ?? d.minimap,
      minimapPlacement: enumOf(MinimapPlacement.values, json['minimapPlacement'], d.minimapPlacement),
      minimapSize: ((json['minimapSize'] as num?)?.toDouble() ?? d.minimapSize).clamp(0.1, 0.5),
    );
  }

  final String templateId;

  /// Enabled fields, in display order.
  final List<WatermarkField> fields;
  final String dateFormatId;

  /// Font height as a fraction of image width.
  final double fontScale;
  final int textColor;
  final int backgroundColor;
  final double opacity;
  final WatermarkPosition position;
  final WatermarkAlign align;
  final bool bold;
  final String note;
  final String projectName;
  final String authorName;

  /// Fixed UTC offset; null means the device timezone.
  final int? utcOffsetMinutes;

  /// Local path of the logo image; empty means none.
  final String logoPath;

  final WatermarkFont font;

  /// Multiplier for the distance between the block and the photo edge.
  final double marginScale;

  final LogoPlacement logoPlacement;

  /// Logo width as a fraction of image width (not used for [LogoPlacement.withText]).
  final double logoSize;
  final double logoOpacity;

  /// Stamp a small map of the shooting location in a corner.
  final bool minimap;
  final MinimapPlacement minimapPlacement;
  final double minimapSize;

  WatermarkConfig copyWith({
    String? templateId,
    List<WatermarkField>? fields,
    String? dateFormatId,
    double? fontScale,
    int? textColor,
    int? backgroundColor,
    double? opacity,
    WatermarkPosition? position,
    WatermarkAlign? align,
    bool? bold,
    String? note,
    String? projectName,
    String? authorName,
    int? utcOffsetMinutes,
    String? logoPath,
    WatermarkFont? font,
    double? marginScale,
    LogoPlacement? logoPlacement,
    double? logoSize,
    double? logoOpacity,
    bool? minimap,
    MinimapPlacement? minimapPlacement,
    double? minimapSize,
    bool clearUtcOffset = false,
  }) =>
      WatermarkConfig(
        templateId: templateId ?? this.templateId,
        fields: fields ?? this.fields,
        dateFormatId: dateFormatId ?? this.dateFormatId,
        fontScale: fontScale ?? this.fontScale,
        textColor: textColor ?? this.textColor,
        backgroundColor: backgroundColor ?? this.backgroundColor,
        opacity: opacity ?? this.opacity,
        position: position ?? this.position,
        align: align ?? this.align,
        bold: bold ?? this.bold,
        note: note ?? this.note,
        projectName: projectName ?? this.projectName,
        authorName: authorName ?? this.authorName,
        utcOffsetMinutes: clearUtcOffset ? null : (utcOffsetMinutes ?? this.utcOffsetMinutes),
        logoPath: logoPath ?? this.logoPath,
        font: font ?? this.font,
        marginScale: marginScale ?? this.marginScale,
        logoPlacement: logoPlacement ?? this.logoPlacement,
        logoSize: logoSize ?? this.logoSize,
        logoOpacity: logoOpacity ?? this.logoOpacity,
        minimap: minimap ?? this.minimap,
        minimapPlacement: minimapPlacement ?? this.minimapPlacement,
        minimapSize: minimapSize ?? this.minimapSize,
      );

  Map<String, dynamic> toJson() => {
        'templateId': templateId,
        'fields': fields.map((e) => e.name).toList(),
        'dateFormatId': dateFormatId,
        'fontScale': fontScale,
        'textColor': textColor,
        'backgroundColor': backgroundColor,
        'opacity': opacity,
        'position': position.name,
        'align': align.name,
        'bold': bold,
        'note': note,
        'projectName': projectName,
        'authorName': authorName,
        'utcOffsetMinutes': utcOffsetMinutes,
        'logoPath': logoPath,
        'font': font.name,
        'marginScale': marginScale,
        'logoPlacement': logoPlacement.name,
        'logoSize': logoSize,
        'logoOpacity': logoOpacity,
        'minimap': minimap,
        'minimapPlacement': minimapPlacement.name,
        'minimapSize': minimapSize,
      };

  @override
  bool operator ==(Object other) =>
      other is WatermarkConfig && _encode() == other._encode();

  String _encode() => toJson().toString();

  @override
  int get hashCode => _encode().hashCode;
}
