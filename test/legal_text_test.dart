import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bakhli/screens/privacy_policy_screen.dart';
import 'package:bakhli/screens/terms_of_service_screen.dart';

void main() {
  testWidgets('privacy screen shows the final text and no draft line', (t) async {
    await t.pumpWidget(const MaterialApp(home: PrivacyPolicyScreen()));
    await t.pump();
    expect(find.text('Privacy Policy'), findsWidgets);
    expect(find.text('Last updated: December 10, 2026'), findsOneWidget);
    expect(find.textContaining('Draft', skipOffstage: false), findsNothing);
    expect(find.textContaining('lawyer', skipOffstage: false), findsNothing);
    expect(find.text('© 2026 Bakhli. All rights reserved.'), findsOneWidget);
    expect(find.textContaining('removed automatically', skipOffstage: false), findsNothing);
  });

  testWidgets('terms screen shows the final text and no draft line', (t) async {
    await t.pumpWidget(const MaterialApp(home: TermsOfServiceScreen()));
    await t.pump();
    expect(find.text('Terms of Service'), findsWidgets);
    expect(find.text('Last updated: December 10, 2026'), findsOneWidget);
    expect(find.textContaining('Draft', skipOffstage: false), findsNothing);
    expect(find.textContaining('lawyer', skipOffstage: false), findsNothing);
    expect(find.text('© 2026 Bakhli. All rights reserved.'), findsOneWidget);
  });
}
