import 'dart:async';

import 'package:bakhli/features/map_howto/pin_howto.dart';

import '../../../flutter_test_config.dart' as root;

// The "Pin the exact location" box is off for these map page tests; it has its own tests.
Future<void> testExecutable(FutureOr<void> Function() testMain) => root.testExecutable(() {
      PinHowToHost.disabled = true;
      return testMain();
    });
