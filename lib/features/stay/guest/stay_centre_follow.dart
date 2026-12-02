/// Keeps a search pick (or any centre change) owed to the Stay map camera until the map is live and has moved there.
class StayCentreFollow {
  bool _pending = false;

  bool get pending => _pending;

  /// True: reload and fit now. False: the map is hidden or paused; the move waits.
  bool centreChanged({required bool mapLive}) {
    _pending = true;
    return mapLive;
  }

  bool fitOnReturn({required bool stale, required bool cameraMoving}) => _pending || (stale && !cameraMoving);

  void fitted() => _pending = false;
}
