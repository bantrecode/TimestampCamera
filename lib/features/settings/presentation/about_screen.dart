import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/update/update_checker.dart';
import '../../../l10n/app_localizations.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key, this.checker});
  final UpdateChecker? checker;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final UpdateChecker _checker = widget.checker ?? UpdateChecker();
  String _version = '';
  bool _checking = false;
  UpdateInfo? _info;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((p) {
      if (mounted) setState(() => _version = p.version);
    }).catchError((_) {});
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _failed = false;
      _info = null;
    });
    final info = await _checker.check(_version);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _info = info;
      _failed = info == null;
    });
  }

  Future<void> _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final info = _info;
    return Scaffold(
      appBar: AppBar(title: Text(l.about)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(l.appName, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          if (_version.isNotEmpty) Text(l.versionLabel(_version), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(l.aboutTagline),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (info != null && info.isNewer) ...[
                  Text(l.updateAvailable(info.latestVersion), style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    icon: const Icon(Icons.download),
                    label: Text(l.downloadUpdate),
                    onPressed: () => _open(info.apkUrl ?? info.pageUrl),
                  ),
                  TextButton(onPressed: () => _open(info.pageUrl), child: Text(l.releaseNotes)),
                ] else ...[
                  if (info != null) Text(l.upToDate),
                  if (_failed) Text(l.updateCheckFailed),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: _checking
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.system_update),
                    label: Text(l.checkForUpdates),
                    onPressed: _checking ? null : _check,
                  ),
                ],
                const SizedBox(height: 4),
                Text(l.updateCheckNote, style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ),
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
