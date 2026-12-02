import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/services/deep_link_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const code = '0123456789abcdef0123456789ABCDEF';
  const trip = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

  test('an invite link carries the code only in the fragment and opens the preview page', () {
    final t = DeepLinkService.outingTarget(Uri.parse('https://developerbymistake.tech/go/p#$code'));
    expect(t, (route: OutingRouteNames.invitePreview, value: code));
  });

  test('an invite link never redeems: it targets the preview page, never the outing page', () {
    final t = DeepLinkService.outingTarget(Uri.parse('https://developerbymistake.tech/go/p#$code'))!;
    expect(t.route, isNot(OutingRouteNames.page));
  });

  test('a code in the query or path is ignored; a bad or missing fragment is ignored', () {
    for (final link in [
      'https://developerbymistake.tech/go/p?code=$code',
      'https://developerbymistake.tech/go/p/$code',
      'https://developerbymistake.tech/go/p',
      'https://developerbymistake.tech/go/p#short',
      'https://developerbymistake.tech/go/p#${code}zz',
      'https://developerbymistake.tech/go/p#<script>',
    ]) {
      expect(DeepLinkService.outingTarget(Uri.parse(link)), isNull, reason: link);
    }
  });

  test('a share link opens the outing page of that trip', () {
    expect(DeepLinkService.outingTarget(Uri.parse('https://developerbymistake.tech/go/o/$trip')), (route: OutingRouteNames.page, value: trip));
  });

  test('a share link without a valid trip id is ignored', () {
    for (final link in [
      'https://developerbymistake.tech/go/o',
      'https://developerbymistake.tech/go/o/not-a-guid',
      'https://developerbymistake.tech/go/o/$trip/extra',
    ]) {
      expect(DeepLinkService.outingTarget(Uri.parse(link)), isNull, reason: link);
    }
  });

  test('listing links and other paths are not outing links', () {
    for (final link in ['https://developerbymistake.tech/go/s/nice-stay', 'https://developerbymistake.tech/go/t/fast-taxi', 'https://developerbymistake.tech/app']) {
      expect(DeepLinkService.outingTarget(Uri.parse(link)), isNull, reason: link);
    }
  });
}
