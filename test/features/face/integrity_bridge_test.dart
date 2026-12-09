import 'package:bakhli/features/face/integrity_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/integrity');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final frames = [
    Uint8List.fromList([1, 2, 3]),
    Uint8List.fromList([4, 5]),
  ];

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  // Reference values computed independently with SHA-256 over the same inputs (server rule: FaceRules.cs).
  test('frame bundle hash is hex SHA-256 over the frames in order', () {
    expect(
      FaceHashes.frameBundle(frames),
      '74f81fe167d99b4cb41d6d0ccda82278caee9f3e2f25d5e5a3936ff3dcec60d0',
    );
    expect(
      FaceHashes.frameBundle([
        Uint8List.fromList([1, 2, 3, 4, 5]),
      ]),
      FaceHashes.frameBundle(frames),
    );
    expect(
      FaceHashes.frameBundle([frames[1], frames[0]]),
      isNot(FaceHashes.frameBundle(frames)),
    );
    expect(
      FaceHashes.frameBundle(const []),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
  });

  test(
    'request hash is base64url without padding and binds seed and frames',
    () {
      final h = FaceHashes.requestHash('seed', FaceHashes.frameBundle(frames));
      expect(h, 'jbioxcUZolPBjhKcwI6nBAJNNttmadHKikx7Olgug1M');
      expect(h.contains(RegExp('[+/=]')), isFalse);
      expect(
        FaceHashes.requestHash('other', FaceHashes.frameBundle(frames)),
        isNot(h),
      );
    },
  );

  test('tokenFor sends the request hash and returns the token', () async {
    MethodCall? seen;
    messenger.setMockMethodCallHandler(channel, (call) async {
      seen = call;
      return 'tok';
    });
    final t = await IntegrityBridge(
      channel: channel,
      cloudProject: 0,
    ).tokenFor('seed', frames);
    expect(t, 'tok');
    expect(seen!.method, 'requestToken');
    expect(seen!.arguments, {
      'hash': 'jbioxcUZolPBjhKcwI6nBAJNNttmadHKikx7Olgug1M',
    });
  });

  test('cloud project is sent only when set', () async {
    MethodCall? seen;
    messenger.setMockMethodCallHandler(channel, (call) async {
      seen = call;
      return 'tok';
    });
    await IntegrityBridge(
      channel: channel,
      cloudProject: 12345,
    ).tokenFor('seed', frames);
    expect((seen!.arguments as Map)['project'], 12345);
  });

  test('every failure answers null', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'unavailable'),
    );
    expect(
      await IntegrityBridge(channel: channel).tokenFor('seed', frames),
      isNull,
    );
    messenger.setMockMethodCallHandler(channel, null);
    expect(
      await IntegrityBridge(channel: channel).tokenFor('seed', frames),
      isNull,
    );
    messenger.setMockMethodCallHandler(channel, (call) async => '');
    expect(
      await IntegrityBridge(channel: channel).tokenFor('seed', frames),
      isNull,
    );
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => 'x' * (IntegrityBridge.maxTokenChars + 1),
    );
    expect(
      await IntegrityBridge(channel: channel).tokenFor('seed', frames),
      isNull,
    );
    expect(
      await IntegrityBridge(channel: channel).tokenFor('', frames),
      isNull,
    );
    expect(
      await IntegrityBridge(channel: channel).tokenFor('seed', const []),
      isNull,
    );
  });

  test('a hung call times out to null', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) => Future.delayed(const Duration(seconds: 5), () => 'late'),
    );
    final t = await IntegrityBridge(
      channel: channel,
      timeout: const Duration(milliseconds: 50),
    ).tokenFor('seed', frames);
    expect(t, isNull);
  });
}
