import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/ai_sync_service.dart';

/// Keeps the offline queue moving while the app is open: on start, when the
/// app returns to the foreground, and once a minute. Does nothing (and uses no
/// network) when no row is waiting for AI.
class AiSyncHost extends StatefulWidget {
  const AiSyncHost({required this.child, super.key});
  final Widget child;

  @override
  State<AiSyncHost> createState() => _AiSyncHostState();
}

class _AiSyncHostState extends State<AiSyncHost> with WidgetsBindingObserver {
  Timer? _timer;

  void _sync() => unawaited(AiSyncService().run().catchError((_) => 0));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _sync());
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
