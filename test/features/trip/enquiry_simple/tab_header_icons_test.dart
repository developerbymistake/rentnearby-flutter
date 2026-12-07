import 'package:bakhli/config/shell_kind.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/widgets/tab_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

Future<void> _pump(WidgetTester t) =>
    t.pumpWidget(const GetMaterialApp(home: Scaffold(body: Center(child: TabHeaderIcons()))));

void main() {
  tearDown(Get.reset);

  testWidgets('traveller: Enquiries beside Notifications, no Chats icon (Chats is a tab)', (t) async {
    Get.put<AuthController>(_Auth()).shellKind.value = ShellKind.seeker;
    await _pump(t);
    expect(find.bySemanticsLabel('Enquiries'), findsOneWidget);
    expect(find.bySemanticsLabel('Chats'), findsNothing);
  });

  testWidgets('hideEnquiries drops Enquiries (Home): the traveller keeps only the bell', (t) async {
    Get.put<AuthController>(_Auth()).shellKind.value = ShellKind.seeker;
    await t.pumpWidget(const GetMaterialApp(home: Scaffold(body: Center(child: TabHeaderIcons(hideEnquiries: true)))));
    expect(find.bySemanticsLabel('Enquiries'), findsNothing);
    expect(find.bySemanticsLabel('Chats'), findsNothing);
    expect(find.bySemanticsLabel('Notifications'), findsOneWidget);
  });

  testWidgets('a seeker-shell non-traveller keeps the Chats icon', (t) async {
    final auth = Get.put<AuthController>(_Auth());
    auth.shellKind.value = ShellKind.seeker;
    auth.roleKey.value = UserRoleKeys.stayOwner;
    await _pump(t);
    expect(find.bySemanticsLabel('Chats'), findsOneWidget);
  });

  testWidgets('the Chats icon follows the session: it comes back when the shell turns owner', (t) async {
    final auth = Get.put<AuthController>(_Auth());
    auth.shellKind.value = ShellKind.seeker;
    await _pump(t);
    expect(find.bySemanticsLabel('Chats'), findsNothing);
    auth.shellKind.value = ShellKind.stayOwner;
    await t.pump();
    expect(find.bySemanticsLabel('Chats'), findsOneWidget);
  });

  testWidgets('owner shell keeps two icons', (t) async {
    Get.put<AuthController>(_Auth()).shellKind.value = ShellKind.stayOwner;
    await _pump(t);
    expect(find.bySemanticsLabel('Enquiries'), findsNothing);
    expect(find.bySemanticsLabel('Chats'), findsOneWidget);
  });
}
