/// Server time as the phone sees it: offset = serverNow - deviceNow, refreshed from every sync reply.
class ServerClock {
  ServerClock({DateTime Function()? device}) : _device = device ?? DateTime.now;

  static ServerClock instance = ServerClock();

  final DateTime Function() _device;
  Duration? _offset;

  bool get isSynced => _offset != null;

  Duration get offset => _offset ?? Duration.zero;

  DateTime now() => _device().add(offset);

  void update(DateTime serverNow) {
    _offset = serverNow.toUtc().difference(_device().toUtc());
  }

  /// Accepts the ISO string a sync reply carries; ignores anything unparsable.
  void updateFromIso(Object? iso) {
    if (iso is! String) return;
    final t = DateTime.tryParse(iso);
    if (t != null) update(t);
  }

  void reset() => _offset = null;
}
