import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.about)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(l.appName, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(l.aboutTagline),
          const SizedBox(height: 24),
          Text(l.privacyTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(l.privacyBody),
          const SizedBox(height: 16),
          for (final t in [l.permCameraWhy, l.permLocationWhy, l.permPhotosWhy]) ...[
            ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.verified_user_outlined), title: Text(t)),
          ],
        ],
      ),
    );
  }
}
