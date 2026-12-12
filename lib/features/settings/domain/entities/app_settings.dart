enum PhotoQuality { max, balanced }

enum PhotoFormat { jpeg, heic }

enum BurstMode { off, auto, on }

/// Output frame ratio (width:height, upright) of photos and videos.
/// [r3x4] is the full sensor frame; the others are center crops of it.
enum FrameAspect {
  r3x4(3, 4, '3:4'),
  r4x5(4, 5, '4:5'),
  r1x1(1, 1, '1:1'),
  r16x9(16, 9, '16:9'),
  r21x9(21, 9, '21:9'),
  r9x16(9, 16, '9:16');

  const FrameAspect(this.width, this.height, this.label);
  final int width;
  final int height;
  final String label;
  double get ratio => width / height;
}

/// How saved files are named.
enum FileNameMode {
  /// PREFIX_20261210_001530_001.jpg
  dateTime,

  /// PREFIX_0001.jpg
  counter,
}

class AppSettings {
  const AppSettings({
    this.quality = PhotoQuality.max,
    this.format = PhotoFormat.jpeg,
    this.watermarkEnabled = true,
    this.burst = BurstMode.auto,
    this.captureWhenSteady = false,
    this.saveOriginal = false,
    this.extensions = false,
    this.grid = false,
    this.languageCode = 'system',
    this.themeMode = 'dark',
    this.onboardingDone = false,
    this.filePrefix = 'TS',
    this.fileNameMode = FileNameMode.dateTime,
    this.photoCounter = 0,
    this.timerSeconds = 0,
    this.intervalSeconds = 0,
    this.touchToShoot = false,
    this.shutterSound = true,
    this.ntpEnabled = false,
    this.scanAfterCapture = false,
    this.minimapOnline = false,
    this.aspect = FrameAspect.r3x4,
  });

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    T pick<T extends Enum>(List<T> v, Object? n, T d) =>
        v.firstWhere((e) => e.name == n, orElse: () => d);
    const d = AppSettings();
    return AppSettings(
      quality: pick(PhotoQuality.values, j['quality'], d.quality),
      format: pick(PhotoFormat.values, j['format'], d.format),
      watermarkEnabled: (j['watermarkEnabled'] as bool?) ?? d.watermarkEnabled,
      burst: pick(BurstMode.values, j['burst'], d.burst),
      captureWhenSteady: (j['captureWhenSteady'] as bool?) ?? d.captureWhenSteady,
      saveOriginal: (j['saveOriginal'] as bool?) ?? d.saveOriginal,
      extensions: (j['extensions'] as bool?) ?? d.extensions,
      grid: (j['grid'] as bool?) ?? d.grid,
      languageCode: (j['languageCode'] as String?) ?? d.languageCode,
      themeMode: (j['themeMode'] as String?) ?? d.themeMode,
      onboardingDone: (j['onboardingDone'] as bool?) ?? d.onboardingDone,
      filePrefix: sanitizePrefix((j['filePrefix'] as String?) ?? d.filePrefix),
      fileNameMode: pick(FileNameMode.values, j['fileNameMode'], d.fileNameMode),
      photoCounter: (j['photoCounter'] as num?)?.toInt() ?? d.photoCounter,
      timerSeconds: (j['timerSeconds'] as num?)?.toInt() ?? d.timerSeconds,
      intervalSeconds: (j['intervalSeconds'] as num?)?.toInt() ?? d.intervalSeconds,
      touchToShoot: (j['touchToShoot'] as bool?) ?? d.touchToShoot,
      shutterSound: (j['shutterSound'] as bool?) ?? d.shutterSound,
      ntpEnabled: (j['ntpEnabled'] as bool?) ?? d.ntpEnabled,
      scanAfterCapture: (j['scanAfterCapture'] as bool?) ?? d.scanAfterCapture,
      minimapOnline: (j['minimapOnline'] as bool?) ?? d.minimapOnline,
      aspect: pick(FrameAspect.values, j['aspect'], d.aspect),
    );
  }

  /// Keeps file-name prefixes safe: letters, digits, '-', '_' (max 24 chars).
  static String sanitizePrefix(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');
    final cut = cleaned.length > 24 ? cleaned.substring(0, 24) : cleaned;
    return cut.isEmpty ? 'TS' : cut;
  }

  final PhotoQuality quality;
  final PhotoFormat format;
  final bool watermarkEnabled;
  final BurstMode burst;
  final bool captureWhenSteady;
  final bool saveOriginal;
  final bool extensions;
  final bool grid;

  /// 'system', 'vi' or 'en'.
  final String languageCode;

  /// 'system', 'light' or 'dark'.
  final String themeMode;
  final bool onboardingDone;

  /// File-name prefix, see [FileNameMode].
  final String filePrefix;
  final FileNameMode fileNameMode;

  /// Running index; also available as a watermark field.
  final int photoCounter;

  /// Countdown before each shot (0 = off).
  final int timerSeconds;

  /// Repeat shooting every N seconds (0 = off).
  final int intervalSeconds;
  final bool touchToShoot;
  final bool shutterSound;

  /// Correct timestamps with network time (fetched in the background).
  final bool ntpEnabled;

  /// After each photo, open the device-scan screen (serial / MAC / model to Excel).
  final bool scanAfterCapture;

  /// Download map tiles from OpenStreetMap in the background (never while capturing).
  final bool minimapOnline;

  /// Frame ratio of saved photos and videos.
  final FrameAspect aspect;

  AppSettings copyWith({
    PhotoQuality? quality,
    PhotoFormat? format,
    bool? watermarkEnabled,
    BurstMode? burst,
    bool? captureWhenSteady,
    bool? saveOriginal,
    bool? extensions,
    bool? grid,
    String? languageCode,
    String? themeMode,
    bool? onboardingDone,
    String? filePrefix,
    FileNameMode? fileNameMode,
    int? photoCounter,
    int? timerSeconds,
    int? intervalSeconds,
    bool? touchToShoot,
    bool? shutterSound,
    bool? ntpEnabled,
    bool? scanAfterCapture,
    bool? minimapOnline,
    FrameAspect? aspect,
  }) =>
      AppSettings(
        quality: quality ?? this.quality,
        format: format ?? this.format,
        watermarkEnabled: watermarkEnabled ?? this.watermarkEnabled,
        burst: burst ?? this.burst,
        captureWhenSteady: captureWhenSteady ?? this.captureWhenSteady,
        saveOriginal: saveOriginal ?? this.saveOriginal,
        extensions: extensions ?? this.extensions,
        grid: grid ?? this.grid,
        languageCode: languageCode ?? this.languageCode,
        themeMode: themeMode ?? this.themeMode,
        onboardingDone: onboardingDone ?? this.onboardingDone,
        filePrefix: filePrefix == null ? this.filePrefix : sanitizePrefix(filePrefix),
        fileNameMode: fileNameMode ?? this.fileNameMode,
        photoCounter: photoCounter ?? this.photoCounter,
        timerSeconds: timerSeconds ?? this.timerSeconds,
        intervalSeconds: intervalSeconds ?? this.intervalSeconds,
        touchToShoot: touchToShoot ?? this.touchToShoot,
        shutterSound: shutterSound ?? this.shutterSound,
        ntpEnabled: ntpEnabled ?? this.ntpEnabled,
        scanAfterCapture: scanAfterCapture ?? this.scanAfterCapture,
        minimapOnline: minimapOnline ?? this.minimapOnline,
        aspect: aspect ?? this.aspect,
      );

  Map<String, dynamic> toJson() => {
        'quality': quality.name,
        'format': format.name,
        'watermarkEnabled': watermarkEnabled,
        'burst': burst.name,
        'captureWhenSteady': captureWhenSteady,
        'saveOriginal': saveOriginal,
        'extensions': extensions,
        'grid': grid,
        'languageCode': languageCode,
        'themeMode': themeMode,
        'onboardingDone': onboardingDone,
        'filePrefix': filePrefix,
        'fileNameMode': fileNameMode.name,
        'photoCounter': photoCounter,
        'timerSeconds': timerSeconds,
        'intervalSeconds': intervalSeconds,
        'touchToShoot': touchToShoot,
        'shutterSound': shutterSound,
        'ntpEnabled': ntpEnabled,
        'scanAfterCapture': scanAfterCapture,
        'minimapOnline': minimapOnline,
        'aspect': aspect.name,
      };
}
