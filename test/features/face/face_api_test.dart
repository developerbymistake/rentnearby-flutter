import 'dart:convert';
import 'dart:typed_data';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/face/face_api.dart';
import 'package:bakhli/features/face/face_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../social/shared/social_test_support.dart';

const _session = {
  'sessionId': '0b1d7ae9-5a4f-4c12-9a32-0c3d2f9a1b11',
  'nonce': 'AbC_dEf-123',
  'steps': ['blink', 'turn_right'],
  'expiresAt': '2026-12-10T10:02:00Z',
  'triesLeft': 3,
  'integrityNonce': 'seed',
};

FaceUpload upload() => FaceUpload(
  sessionId: _session['sessionId']! as String,
  attempt: 1,
  frames: [
    for (var i = 0; i < 3; i++) Uint8List.fromList([0xFF, 0xD8, 0xFF, i]),
  ],
  meta: const {'nonce': 'n', 'deviceId': 'd', 'lens': 'front'},
);

void main() {
  setUpAll(initSocialTestStorage);
  late SocialFakeServer server;
  setUp(() => server = installServer());
  const api = HttpFaceApi();

  test('status reads the five fields of CONTRACT_B 0.2', () async {
    server.on('GET', '/face/status', {
      'status': 'Verified',
      'verifiedAt': '2026-12-09T08:00:00Z',
      'triesLeft': 3,
      'nextTryAt': null,
      'photoCount': 2,
      'lastResult': {'state': 'Verified'},
    });
    final r = await api.status();
    final s = (r as BuddyOk<FaceStatusInfo>).value;
    expect(s.verified, isTrue);
    expect(s.verifiedAt, DateTime.utc(2026, 12, 9, 8));
    expect(s.photoCount, 2);
    expect(s.lastResult, FaceUserState.verified);
  });

  test(
    'a hint is read on the check and the status; anything else is null',
    () async {
      for (final h in FaceHint.values) {
        server.on('GET', '/face/checks/h', {
          'state': 'NotPassed',
          'triesLeft': 2,
          'hint': h.wire,
        });
        expect(
          ((await api.check('h')) as BuddyOk<FaceCheckInfo>).value.hint,
          h,
        );
        server.on('GET', '/face/status', {
          'status': 'Rejected',
          'triesLeft': 2,
          'lastResult': {'state': 'NotPassed', 'hint': h.wire},
        });
        expect(
          ((await api.status()) as BuddyOk<FaceStatusInfo>).value.lastHint,
          h,
        );
      }
      for (final bad in <Object?>[null, '', 'Whatever', 5, true]) {
        server.on('GET', '/face/checks/b', {
          'state': 'NotPassed',
          'triesLeft': 2,
          'hint': bad,
        });
        expect(
          ((await api.check('b')) as BuddyOk<FaceCheckInfo>).value.hint,
          isNull,
          reason: '$bad',
        );
        expect(FaceHint.parse(bad), isNull);
      }
      server.on('GET', '/face/checks/n', {
        'state': 'NotPassed',
        'triesLeft': 2,
      });
      expect(
        ((await api.check('n')) as BuddyOk<FaceCheckInfo>).value.hint,
        isNull,
      );
    },
  );

  test('a session sends only the device id and parses the answer', () async {
    server.on('POST', '/face/sessions', _session);
    final r = await api.createSession('device-9');
    final s = (r as BuddyOk<FaceSession>).value;
    expect(s.steps, [FaceStep.blink, FaceStep.turnRight]);
    expect(s.integrityNonce, 'seed');
    expect(server.calls('POST', '/face/sessions').single.data, {
      'deviceId': 'device-9',
    });
  });

  test(
    'a session answer that is not usable is a failure, never a half session',
    () async {
      server.on('POST', '/face/sessions', {
        ..._session,
        'steps': ['blink'],
      });
      final r = await api.createSession('d');
      expect(r, isA<BuddyFailed<FaceSession>>());
      expect(FaceFail.of(r), FaceFail.server);
    },
  );

  test(
    'frames go as multipart: frame[] files, a meta text part, the Idempotency-Key header; the 202 gives the check id',
    () async {
      final up = upload();
      server.on('POST', '/face/sessions/${up.sessionId}/frames', {
        'checkId': 'c-77',
      }, status: 202);
      final r = await api.sendFrames(up);
      expect((r as BuddyOk<String>).value, 'c-77');
      final call = server
          .calls('POST', '/face/sessions/${up.sessionId}/frames')
          .single;
      expect(call.headers['Idempotency-Key'], '${up.sessionId}:1');
      final form = call.data as FormData;
      expect(form.files.map((f) => f.key), ['frame[]', 'frame[]', 'frame[]']);
      expect(
        form.files.every((f) => f.value.contentType?.mimeType == 'image/jpeg'),
        isTrue,
      );
      final meta = form.fields.singleWhere((f) => f.key == 'meta');
      expect(jsonDecode(meta.value), {
        'nonce': 'n',
        'deviceId': 'd',
        'lens': 'front',
      });
    },
  );

  test('a check answer is read; an unknown state reads as TryAgain', () async {
    server.on('GET', '/face/checks/c1', {
      'state': 'Review',
      'triesLeft': 2,
      'nextTryAt': null,
    });
    expect(
      ((await api.check('c1')) as BuddyOk<FaceCheckInfo>).value.state,
      FaceUserState.review,
    );
    server.on('GET', '/face/checks/c2', {'state': 'Weird', 'triesLeft': 1});
    expect(
      ((await api.check('c2')) as BuddyOk<FaceCheckInfo>).value.state,
      FaceUserState.tryAgain,
    );
  });

  test(
    'every error type of CONTRACT_B 0.6 maps to its FaceFail; the server text is never used',
    () async {
      final table = <(String, int), FaceFail>{
        ('FaceBusy', 503): FaceFail.busy,
        ('FaceDisabled', 503): FaceFail.server,
        ('TooManyRequests', 429): FaceFail.limited,
        ('FaceTriesExhausted', 429): FaceFail.triesExhausted,
        ('PhotosRequired', 400): FaceFail.photosRequired,
        ('ProfileRequired', 403): FaceFail.photosRequired,
        ('FaceAlreadyVerified', 409): FaceFail.alreadyVerified,
        ('FaceAttemptActive', 409): FaceFail.attemptActive,
        ('FaceLocationMissing', 400): FaceFail.locationMissing,
        ('FaceSessionExpired', 409): FaceFail.sessionExpired,
        ('FaceFramesInvalid', 400): FaceFail.invalid,
        ('NotFound', 404): FaceFail.notFound,
        ('SomethingNew', 503): FaceFail.busy,
        ('SomethingNew', 429): FaceFail.limited,
        ('SomethingNew', 418): FaceFail.server,
      };
      for (final e in table.entries) {
        server.refuse(
          'POST',
          '/face/sessions',
          status: e.key.$2,
          type: e.key.$1,
          message: 'SECRET SERVER TEXT',
          data: const {'retryAfterSeconds': 60},
        );
        final r = await api.createSession('d');
        expect(FaceFail.of(r), e.value, reason: '${e.key}');
      }
    },
  );

  test('a bare 413 without an envelope is an invalid capture', () async {
    server.routes['POST /face/sessions'] = (413, <String, dynamic>{});
    expect(FaceFail.of(await api.createSession('d')), FaceFail.invalid);
  });

  test('a bare 500 and a missing route read as server', () async {
    server.routes['POST /face/sessions'] = (500, <String, dynamic>{});
    expect(FaceFail.of(await api.createSession('d')), FaceFail.server);
  });

  group('models', () {
    test('a session needs 2 distinct known steps', () {
      Map<String, dynamic> with_(Object steps) => {..._session, 'steps': steps};
      expect(FaceSession.tryParse(with_(['blink', 'blink'])), isNull);
      expect(FaceSession.tryParse(with_(['blink', 'smile'])), isNull);
      expect(
        FaceSession.tryParse(with_(['blink', 'turn_left', 'turn_right'])),
        isNull,
      );
      expect(FaceSession.tryParse(with_('blink')), isNull);
      expect(FaceSession.tryParse({..._session, 'nonce': ''}), isNull);
      expect(
        FaceSession.tryParse({..._session, 'integrityNonce': null}),
        isNull,
      );
      expect(FaceSession.tryParse(with_(['turn_left', 'turn_right']))!.steps, [
        FaceStep.turnLeft,
        FaceStep.turnRight,
      ]);
    });

    test('a result state tells the Profile status it leaves behind', () {
      expect(FaceUserState.notPassed.statusKey, 'Rejected');
      expect(FaceUserState.tryAgain.statusKey, 'None');
      expect(FaceUserState.review.statusKey, 'Review');
      expect(FaceUserState.verified.statusKey, 'Verified');
    });
  });
}
