import 'dart:async';

import 'package:flutter/widgets.dart';

/// Time left until [at] on the server clock ([skew] = server minus device); one timer per widget, it wakes once a minute
/// and stops at zero, then calls [onDone].
class CountdownText extends StatefulWidget {
  const CountdownText({super.key, required this.at, required this.skew, required this.format, this.style, this.onDone, this.now});

  final DateTime at;
  final Duration skew;
  final String Function(Duration left) format;
  final TextStyle? style;
  final VoidCallback? onDone;

  /// Test clock (device time); null = the real clock.
  final DateTime Function()? now;

  static Duration leftOf(DateTime at, Duration skew, DateTime deviceNow) {
    final left = at.toUtc().difference(deviceNow.toUtc().add(skew));
    return left.isNegative ? Duration.zero : left;
  }

  @override
  State<CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<CountdownText> {
  Timer? _timer;

  Duration get _left => CountdownText.leftOf(widget.at, widget.skew, (widget.now ?? DateTime.now)());

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(CountdownText old) {
    super.didUpdateWidget(old);
    if (old.at != widget.at || old.skew != widget.skew) _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final left = _left;
    if (left == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDone?.call();
      });
      return;
    }
    final toNextMinute = Duration(microseconds: left.inMicroseconds % Duration.microsecondsPerMinute);
    final wait = toNextMinute == Duration.zero ? const Duration(minutes: 1) : toNextMinute;
    _timer = Timer(wait < left ? wait : left, () {
      if (!mounted) return;
      setState(() {});
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(widget.format(_left), maxLines: 1, style: widget.style);
}
