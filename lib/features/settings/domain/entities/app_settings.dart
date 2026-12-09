enum PhotoQuality { max, balanced }

enum PhotoFormat { jpeg, heic }

enum BurstMode { off, auto, on }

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
    this.themeMode = 'system',
    this.onboardingDone = false,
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
    );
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
      };
}
