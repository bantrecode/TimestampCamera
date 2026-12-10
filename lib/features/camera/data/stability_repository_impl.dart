import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

import '../../../core/constants/quality_thresholds.dart';
import '../domain/repositories/support_repositories.dart';

/// Averages gyroscope + linear acceleration over a short sliding window.
class StabilityRepositoryImpl implements StabilityRepository {
  StabilityRepositoryImpl() {
    _start();
  }

  final _samples = Queue<(DateTime, double)>();
  final _controller = StreamController<double>.broadcast();
  double _gyro = 0;
  double _accel = 0;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  double _current = double.infinity;
  DateTime _lastEmit = DateTime.fromMillisecondsSinceEpoch(0);

  void _start() {
    const period = Duration(milliseconds: 20);
    _gyroSub = gyroscopeEventStream(samplingPeriod: period).listen((e) {
      _gyro = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
      _push();
    }, onError: (_) {});
    _accelSub = userAccelerometerEventStream(samplingPeriod: period).listen((e) {
      _accel = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    }, onError: (_) {});
  }

  void _push() {
    final now = DateTime.now();
    _samples.addLast((now, _gyro + 0.5 * _accel));
    while (_samples.isNotEmpty && now.difference(_samples.first.$1) > QualityThresholds.stabilityWindow) {
      _samples.removeFirst();
    }
    // Need a reasonably full window before declaring anything.
    if (_samples.length < 3) return;
    _current = _samples.fold<double>(0, (a, s) => a + s.$2) / _samples.length;
    // Publish at ~10 Hz at most; sensors run at ~50 Hz and the UI only needs
    // a steady/unsteady signal.
    if (now.difference(_lastEmit) >= const Duration(milliseconds: 100)) {
      _lastEmit = now;
      _controller.add(_current);
    }
  }

  @override
  Stream<double> get motion => _controller.stream;

  @override
  bool get isSteady => _current < QualityThresholds.steadyMotion;

  @override
  Future<bool> waitUntilSteady(Duration maxWait) async {
    // No sensor data (e.g. emulator): do not delay the shot.
    if (_current == double.infinity) return true;
    if (isSteady) return true;
    final completer = Completer<bool>();
    late StreamSubscription<double> sub;
    final timer = Timer(maxWait, () {
      if (!completer.isCompleted) completer.complete(false);
    });
    sub = motion.listen((v) {
      if (v < QualityThresholds.steadyMotion && !completer.isCompleted) completer.complete(true);
    });
    final result = await completer.future;
    timer.cancel();
    await sub.cancel();
    return result;
  }

  Future<void> dispose() async {
    await _gyroSub?.cancel();
    await _accelSub?.cancel();
    await _controller.close();
  }
}
