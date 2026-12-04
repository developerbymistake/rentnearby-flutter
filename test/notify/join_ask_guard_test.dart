import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// A join that went through (joined or request sent) asks for notification permission on the two live join flows.
void main() {
  const flows = {
    'lib/features/outings/requests/join_cta.dart': 'Future<void> _send() async',
    'lib/features/outings/invite/invite_preview_screen.dart': 'Future<void> _redeem() async',
  };

  for (final MapEntry(key: path, value: method) in flows.entries) {
    test('$path asks after a successful join', () {
      final source = File(path).readAsStringSync().replaceAll('\r\n', '\n');
      expect(source, contains("import '../../../services/notification_service.dart';"));
      final body = source.substring(source.indexOf(method));
      final ok = body.indexOf('case OutingOk<JoinResult>');
      final ask = body.indexOf('NotificationService.askAtGoodMoment();');
      expect(ok, greaterThan(0));
      expect(ask, greaterThan(ok));
      // Before the joined / request-sent split, so both outcomes ask.
      expect(ask, lessThan(body.indexOf('if (value.joined)')));
    });
  }
}
