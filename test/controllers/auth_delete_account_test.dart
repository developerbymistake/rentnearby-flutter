import 'dart:convert';
import 'dart:typed_data';

import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/plan_controller.dart';
import 'package:bakhli/screens/profile_screen.dart';
import 'package:bakhli/services/api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;

import '../support/five_sizes.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.status, this.body);
  final int status;
  final Map<String, dynamic> body;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString(jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

class _HtmlAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString('<html>Bad gateway</html>', 502, headers: {
        Headers.contentTypeHeader: ['text/html'],
      });

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _blocked(List<String> codes) => {
      'status': '409',
      'error': {'type': 'AccountHasActiveItems', 'message': 'blocked'},
      'data': {
        'reasons': [for (final c in codes) {'code': c, 'message': 'server $c'}],
      },
    };

void main() {
  late AuthController auth;

  setUp(() async {
    Get.testMode = true;
    ApiService.init();
    auth = AuthController();
  });

  tearDown(Get.reset);

  void respond(int status, Map<String, dynamic> body) => ApiService.dio.httpClientAdapter = _Adapter(status, body);

  test('409 AccountHasActiveItems returns every mapped reason and shows no toast', () async {
    respond(409, _blocked(['ActiveTaxiBooking', 'SelectedTaxiOffer', 'LiveListing']));
    final lines = await auth.deleteAccount();
    expect(lines, [
      'You have an active taxi booking. You can delete your account after it ends.',
      'A traveller has chosen you. Confirm or decline the trip first.',
      'Take your listing offline first.',
    ]);
    expect(auth.isLoading.value, false);
  });

  for (final c in const ['ActiveTaxiBooking', 'ActiveStayBooking', 'SelectedTaxiOffer', 'OpenTaxiRequest', 'OpenStayEnquiry', 'LiveListing']) {
    test('delete flow returns one line for $c', () async {
      respond(409, _blocked([c]));
      final lines = await auth.deleteAccount();
      expect(lines, hasLength(1));
      expect(lines!.single, isNot('server $c'));
    });
  }

  test('a body that is not the API envelope never throws out of the helpers', () async {
    ApiService.dio.httpClientAdapter = _HtmlAdapter();
    expect(await auth.deleteAccount(), isNull);
    expect(auth.isLoading.value, false);
    expect(await auth.saveName('Rahul'), ErrorMessages.serverUnavailable);
    expect(auth.isLoading.value, false);
  });

  test('only a rejected code counts as an OTP attempt', () async {
    respond(400, {'status': '400', 'error': {'type': 'InvalidOtp', 'message': 'Invalid OTP'}});
    expect(await auth.verifyLoginOtp('9876543210', '1111'), ErrorMessages.incorrectOtp);
    expect(auth.otpFailureNotCounted, false);
    respond(500, {'status': '500', 'error': {'type': 'InternalServerError', 'message': 'x'}});
    expect(await auth.verifyLoginOtp('9876543210', '1111'), ErrorMessages.couldNotVerifyCode);
    expect(auth.otpFailureNotCounted, true);
    respond(429, {'status': '429', 'error': {'type': 'TooManyRequests', 'message': 'x'}, 'data': {'retryAfterSeconds': 1500}});
    expect(await auth.verifyLoginOtp('9876543210', '1111'), 'Limit reached. Try again after 25 minutes.');
    expect(auth.otpFailureNotCounted, true);
  });

  test('a failed plan load names its cause', () {
    DioException failure(DioExceptionType type, [int? status]) {
      final options = RequestOptions(path: '/plans/me');
      return DioException(
        requestOptions: options,
        type: type,
        response: status == null ? null : Response(requestOptions: options, statusCode: status, data: const <String, dynamic>{}),
      );
    }

    expect(PlanController.loadFailureLine(failure(DioExceptionType.connectionError)), ErrorMessages.offline);
    expect(PlanController.loadFailureLine(failure(DioExceptionType.badResponse, 500)), ErrorMessages.couldNotLoad);
    expect(PlanController.loadFailureLine(Exception('x')), ErrorMessages.couldNotLoad);
  });

  test('other errors return null and keep the old toast path', () async {
    respond(500, {'status': '500', 'error': {'type': 'Server', 'message': 'x'}});
    expect(await auth.deleteAccount(), isNull);
    respond(409, {'status': '409', 'error': {'type': 'Other', 'message': 'x'}});
    expect(await auth.deleteAccount(), isNull);
  });

  testWidgets('blocked dialog shows every reason in full, no ellipsis', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const reasons = [
      'You have an active taxi booking. You can delete your account after it ends.',
      'You have an active stay booking. You can delete your account after it ends.',
      'A traveller has chosen you. Confirm or decline the trip first.',
      'Take your listing offline first.',
    ];
    var closed = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: AccountDeleteBlockedDialog(reasons: reasons, onClose: () => closed++)),
    ));
    await tester.pumpAndSettle();
    for (final r in reasons) {
      final f = find.text(r, skipOffstage: false);
      expect(f, findsOneWidget);
      expect((tester.widget<Text>(f)).maxLines, isNull);
      expect((tester.widget<Text>(f)).overflow, isNot(TextOverflow.ellipsis));
    }
    expect(find.text('OK'), findsOneWidget);
    expect(find.text('Close'), findsNothing);
    await tester.tap(find.text('OK'));
    expect(closed, 1);
  });

  const longReasons = [
    'You have an active taxi booking. You can delete your account after it ends.',
    'You have an active stay booking. You can delete your account after it ends.',
    'A traveller has chosen you. Confirm or decline the trip first.',
  ];

  for (final size in fiveSizes) {
    testWidgets('blocked dialog has one OK button at ${sizeLabel(size)}', (tester) async {
      var closed = 0;
      await pumpAtSize(
        tester,
        Scaffold(body: AccountDeleteBlockedDialog(reasons: longReasons, onClose: () => closed++)),
        size,
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      expect(find.text('OK'), findsOneWidget);
      expect(find.text('Close'), findsNothing);
      for (final r in longReasons) {
        expect(find.text(r, skipOffstage: false), findsOneWidget);
      }
      await tester.ensureVisible(find.text('OK'));
      await tester.pump();
      await tester.tap(find.text('OK'));
      expect(closed, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
