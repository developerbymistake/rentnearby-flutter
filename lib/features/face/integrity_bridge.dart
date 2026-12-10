import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';

/// Hash helpers that must match the server (FaceRules.FrameBundleHash and FaceRules.IntegrityRequestHash).
class FaceHashes {
  const FaceHashes._();

  /// Lowercase hex SHA-256 over the raw JPEG bytes of the frames, in the order they are sent.
  static String frameBundle(List<Uint8List> frames) {
    final sink = _Capture();
    final conv = sha256.startChunkedConversion(sink);
    for (final f in frames) {
      conv.add(f);
    }
    conv.close();
    return sink.digest!.toString();
  }

  static String requestHash(String seed, String frameHash) {
    final d = sha256.convert(utf8.encode('$seed|$frameHash'));
    return base64Url.encode(d.bytes).replaceAll('=', '');
  }
}

class _Capture implements Sink<Digest> {
  Digest? digest;

  @override
  void add(Digest data) => digest = data;

  @override
  void close() {}
}

class IntegrityBridge {
  IntegrityBridge({
    MethodChannel? channel,
    Duration? timeout,
    int? cloudProject,
  }) : _channel = channel ?? const MethodChannel(channelName),
       _timeout = timeout ?? defaultTimeout,
       _cloudProject = cloudProject ?? _envProject;

  static const String channelName = 'bakhli/integrity';
  static const String _request = 'requestToken';
  static const int maxTokenChars = 8192; // server limit (CONTRACT_B meta)
  static const Duration defaultTimeout = Duration(seconds: 20); // to measure
  static const int _envProject = int.fromEnvironment('PLAY_INTEGRITY_PROJECT');

  static final IntegrityBridge instance = IntegrityBridge();

  final MethodChannel _channel;
  final Duration _timeout;
  final int _cloudProject;

  Future<String?> tokenFor(String seed, List<Uint8List> frames) {
    if (seed.isEmpty || frames.isEmpty) return Future.value();
    return _ask(FaceHashes.requestHash(seed, FaceHashes.frameBundle(frames)));
  }

  Future<String?> _ask(String hash) async {
    try {
      final args = <String, Object?>{'hash': hash};
      if (_cloudProject > 0) args['project'] = _cloudProject;
      final token = await _channel
          .invokeMethod<String>(_request, args)
          .timeout(_timeout);
      if (token == null || token.isEmpty || token.length > maxTokenChars)
        return _none('badToken length=${token?.length}');
      return token;
    } on MissingPluginException {
      return _none('missingPlugin');
    } on PlatformException catch (e) {
      // The native side sends the Play Integrity error number as the message; any other text is not logged.
      return _none('platform ${e.code} error=${int.tryParse(e.message ?? '')}');
    } on TimeoutException {
      return _none('timeout seconds=${_timeout.inSeconds}');
    }
  }

  String? _none(String why) {
    debugPrint('face.fail integrity $why project=${_cloudProject > 0}');
    return null;
  }
}
