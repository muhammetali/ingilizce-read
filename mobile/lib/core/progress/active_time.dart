import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/error_log.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';

/// Measures how long the reader really reads: while there is sound, and for a while after every touch.
class ActiveTimeMeter {
  /// Whoever neither listens nor touches anything for this long is not reading any more.
  static const patience = Duration(seconds: 30);

  /// Not the time of day, which the reader or the network can put right in between.
  final _running = clock.stopwatch()..start();
  Duration _counted = Duration.zero;
  Duration _until = Duration.zero;
  Duration _lastSign = Duration.zero;
  bool _sound = false;

  /// The reader did something.
  void touch() {
    _count();
    _lastSign = _until;
  }

  void sound({required bool on}) {
    if (on == _sound) return;
    touch();
    _sound = on;
  }

  /// The whole seconds since the last time. What is left over stays for the next one.
  int take() {
    _count();
    final seconds = _counted.inSeconds;
    _counted -= Duration(seconds: seconds);
    return seconds;
  }

  /// Writes down what [take] gives.
  Future<void> write(EventLog log, {required ActiveScreen screen, String? storyId}) async {
    final seconds = take();
    if (seconds > 0) await log.append(ActiveTime(seconds: seconds, screen: screen, storyId: storyId));
  }

  /// Goes on from here; what was in between does not count.
  void resume() {
    _until = _lastSign = _running.elapsed;
  }

  void _count() {
    final now = _running.elapsed;
    final end = _sound || now < _lastSign + patience ? now : _lastSign + patience;
    if (end > _until) _counted += end - _until;
    _until = now;
  }
}

/// Counts the time that [child] is used and writes it down when the screen goes or the app is left.
class ActiveTimeScope extends ConsumerStatefulWidget {
  const ActiveTimeScope({super.key, required this.screen, this.storyId, this.meter, this.sound, required this.child});

  final ActiveScreen screen;

  /// The story that the time is spent on.
  final String? storyId;

  /// For a screen that also writes the time down itself.
  final ActiveTimeMeter? meter;

  /// Whether something is being played.
  final ValueListenable<bool>? sound;
  final Widget child;

  @override
  ConsumerState<ActiveTimeScope> createState() => _ActiveTimeScopeState();
}

class _ActiveTimeScopeState extends ConsumerState<ActiveTimeScope> {
  late final ActiveTimeMeter _meter = widget.meter ?? ActiveTimeMeter();
  late final EventLog _log;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _log = ref.read(eventLogProvider);
    _lifecycle = AppLifecycleListener(onHide: _write, onShow: _meter.resume);
    widget.sound?.addListener(_onSound);
    _onSound();
  }

  @override
  void didUpdateWidget(ActiveTimeScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sound == widget.sound) return;
    oldWidget.sound?.removeListener(_onSound);
    widget.sound?.addListener(_onSound);
    _onSound();
  }

  @override
  void dispose() {
    widget.sound?.removeListener(_onSound);
    _lifecycle.dispose();
    _write();
    super.dispose();
  }

  void _onSound() => _meter.sound(on: widget.sound?.value ?? false);

  void _write() => unawaited(attempt(_meter.write(_log, screen: widget.screen, storyId: widget.storyId)));

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _meter.touch(),
    onPointerMove: (_) => _meter.touch(),
    child: widget.child,
  );
}
