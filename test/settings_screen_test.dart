import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timestamp_camera/app/providers.dart';
import 'package:timestamp_camera/features/settings/domain/entities/app_settings.dart';
import 'package:timestamp_camera/features/settings/presentation/settings_screen.dart';
import 'package:timestamp_camera/l10n/app_localizations.dart';

Future<ProviderContainer> _pump(WidgetTester tester, {Locale locale = const Locale('en')}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
  addTearDown(container.dispose);
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        GlobalCupertinoLocalizations.delegate,
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: const SettingsScreen(),
    ),
  ));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('toggling "Capture when steady" updates and persists settings', (tester) async {
    final c = await _pump(tester);
    expect(c.read(settingsProvider).captureWhenSteady, isFalse);
    await tester.tap(find.text('Capture when steady'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).captureWhenSteady, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_settings_v1'), contains('"captureWhenSteady":true'));
  });

  testWidgets('quality segmented button switches to Balanced', (tester) async {
    final c = await _pump(tester);
    await tester.tap(find.text('Balanced'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).quality, PhotoQuality.balanced);
  });

  testWidgets('renders Vietnamese strings', (tester) async {
    await _pump(tester, locale: const Locale('vi'));
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(find.text('Chụp khi máy ổn định'), findsOneWidget);
  });
}
