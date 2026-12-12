import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timestamp_camera/app/providers.dart';
import 'package:timestamp_camera/app/router.dart';
import 'package:timestamp_camera/features/gallery/domain/entities/photo_record.dart';
import 'package:timestamp_camera/features/gallery/presentation/photo_view_screen.dart';
import 'package:timestamp_camera/l10n/app_localizations.dart';

/// Regression: the bottom action bar must fit (no overflow) on narrow phones,
/// with long Vietnamese labels, large text and the maximum number of actions.
Future<void> _pump(WidgetTester tester, {required Locale locale, required Size size, double textScale = 1}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        GlobalCupertinoLocalizations.delegate,
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: PhotoViewScreen(
        args: ViewArgs(
          record: PhotoRecord(
            path: 'missing.jpg',
            takenAt: DateTime(2026, 12, 12, 16, 34),
            width: 4000,
            height: 3000,
            sizeBytes: 3 * 1048576,
            latitude: 10.77,
            longitude: 106.7,
            sha256: 'a' * 64,
          ),
          justCaptured: true,
          saved: true,
        ),
      ),
    ),
  ));
  await tester.pump();
}

void main() {
  for (final locale in const [Locale('vi'), Locale('en')]) {
    for (final (w, scale) in const [(360.0, 1.0), (320.0, 1.0), (360.0, 1.3), (320.0, 1.5)]) {
      testWidgets('action bar fits: ${locale.languageCode} ${w}px x$scale', (tester) async {
        await _pump(tester, locale: locale, size: Size(w, 700), textScale: scale);
        expect(tester.takeException(), isNull);
        final l = await AppLocalizations.delegate.load(locale);
        // Every action is on screen, inside the viewport width.
        for (final label in [l.saved, l.share, l.scanInfoShort, l.rename, l.delete, l.retake]) {
          final r = tester.getRect(find.text(label));
          expect(r.left, greaterThanOrEqualTo(0), reason: label);
          expect(r.right, lessThanOrEqualTo(w), reason: label);
        }
      });
    }
  }
}
