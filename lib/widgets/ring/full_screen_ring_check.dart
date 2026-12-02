import 'package:flutter/widgets.dart';

import '../../services/system_settings_channel.dart';

/// Reads the Android 14+ full-screen alert right on open and on every return to the app (after the settings page).
mixin FullScreenRingCheck<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  bool fullScreenOff = false;

  SystemSettingsChannel get fullScreenSettings;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _readFullScreen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _readFullScreen();
  }

  Future<void> _readFullScreen() async {
    final allowed = await fullScreenSettings.canUseFullScreenIntent();
    if (mounted && fullScreenOff == allowed) setState(() => fullScreenOff = !allowed);
  }
}
