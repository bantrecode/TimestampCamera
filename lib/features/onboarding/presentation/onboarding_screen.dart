import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../l10n/app_localizations.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _pageCount = 4;

  Future<void> _finish() async {
    // Ask for the permissions with the reasons already explained on screen.
    await [Permission.camera, Permission.locationWhenInUse].request();
    await ref.read(settingsProvider.notifier).update((s) => s.copyWith(onboardingDone: true));
    if (mounted) context.go(AppRoutes.camera);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final pages = [
      (Icons.high_quality, l.onb1Title, l.onb1Body),
      (Icons.schedule, l.onb2Title, l.onb2Body),
      (Icons.lock_outline, l.onb3Title, l.onb3Body),
      (Icons.verified_user_outlined, l.onb4Title, '${l.permCameraWhy}\n\n${l.permLocationWhy}\n\n${l.permPhotosWhy}'),
    ];
    final last = _page == _pageCount - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) {
                  final (icon, title, body) = pages[i];
                  return Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(icon, size: 96, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(height: 32),
                      Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 16),
                      Text(body, textAlign: TextAlign.center),
                    ]),
                  );
                },
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _pageCount; i++)
                Container(
                  margin: const EdgeInsets.all(4),
                  width: i == _page ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: i == _page ? Theme.of(context).colorScheme.primary : Colors.grey,
                  ),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: last ? _finish : () => _controller.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                  child: Text(last ? l.grantAndStart : l.next),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
