import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/explore/search/search_routes.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/requests/join_cta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/real_phone.dart';
import 'search_test_kit.dart';

void main() {
  tearDown(Get.reset);

  // S7b = create_plan_mock.html J2d: note "No seats left" over a flat grey "Full" pill (#D9DBE6, ink #6B7088, no glow).
  testWidgets('S7b: a full plan opened from a result shows the J2d button', (t) async {
    final raw = sample('outing_page_visitor_not_open.json');
    final o = Outing.parse(raw);
    final v = OutingViewer.fromJson(Map<String, dynamic>.from(raw['viewer'] as Map));
    expect(JoinCtaRules.of(o, v), JoinCtaState.full);
    await pumpPhone(t, Scaffold(body: Center(child: JoinCta(outing: o, viewer: v, onChanged: () {}))));
    expect(find.text(OutingStrings.full), findsOneWidget);
    expect(find.text(OutingStrings.noSeatsLeft(o.kind)), findsOneWidget);
    final pill = t.widget<GradientPillButton>(find.byKey(JoinCta.buttonKey));
    expect(pill.enabled, isFalse);
    expect(pill.offColor, JoinCtaLook.offFill);
    expect(pill.offColor, const Color(0xFFD9DBE6));
    expect(pill.offLabelColor, const Color(0xFF6B7088));
    final flat = find.descendant(
      of: find.byKey(JoinCta.buttonKey),
      matching: find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).color == JoinCtaLook.offFill),
    );
    expect(flat, findsOneWidget);
    expect((t.widget<DecoratedBox>(flat).decoration as BoxDecoration).boxShadow, isNull, reason: 'J2d .fab.pend has no shadow');
    await t.tap(find.byKey(JoinCta.buttonKey));
    await t.pump();
    expect(find.text(OutingStrings.full), findsOneWidget, reason: 'the full pill does nothing');
  });

  test('the search page list registers the four routes of this lane', () {
    expect(exploreSearchPages.map((p) => p.name), [ExploreRouteNames.search, ExploreRouteNames.place, ExploreRouteNames.results, ExploreRouteNames.cityPlans]);
    for (final p in exploreSearchPages) {
      expect(ExploreRouteNames.travellerOnly, contains(p.name));
    }
  });
}
