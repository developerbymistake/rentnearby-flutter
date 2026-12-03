// ignore_for_file: use_build_context_synchronously
import 'package:bakhli/design/design.dart';
import 'package:bakhli/services/top_route_observer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _tab = GlobalKey<NavigatorState>();
final _root = GlobalKey<NavigatorState>();

Future<void> _pumpShell(WidgetTester t) async {
  await t.pumpWidget(MaterialApp(
    navigatorKey: _root,
    navigatorObservers: [TopRouteObserver()],
    home: Scaffold(body: Navigator(key: _tab, onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const Text('tab')))),
  ));
}

Future<BuildContext> _open(WidgetTester t, BuildContext from, String label) async {
  late BuildContext inside;
  AppSheet.show<void>(from, builder: (c) {
    inside = c;
    return SizedBox(height: 100, child: Text(label));
  });
  await t.pumpAndSettle();
  return inside;
}

BuildContext _tabContext() => _tab.currentState!.overlay!.context;

void main() {
  testWidgets('a sheet opened from a tab sits on the root navigator and closes with the shell sheets', (t) async {
    await _pumpShell(t);
    final first = await _open(t, _tabContext(), 'one');
    expect(Navigator.of(first), _root.currentState);
    await _open(t, first, 'two');
    expect(AppSheet.hasShellSheet, isTrue);

    AppSheet.dismissShellSheets();
    await t.pumpAndSettle();
    expect(find.text('one'), findsNothing);
    expect(find.text('two'), findsNothing);
    expect(find.text('tab'), findsOneWidget);
    expect(AppSheet.hasShellSheet, isFalse);
  });

  testWidgets('only the sheet is removed when a dialog is above it', (t) async {
    await _pumpShell(t);
    final sheet = await _open(t, _tabContext(), 'one');
    showDialog<void>(context: sheet, builder: (_) => const Text('dialog'));
    await t.pumpAndSettle();

    AppSheet.dismissShellSheets();
    await t.pumpAndSettle();
    expect(find.text('one'), findsNothing);
    expect(find.text('dialog'), findsOneWidget);
  });

  testWidgets('a sheet opened from a pushed page is left alone', (t) async {
    await _pumpShell(t);
    _root.currentState!.push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/page'), builder: (_) => const Scaffold(body: Text('page'))));
    await t.pumpAndSettle();
    await _open(t, t.element(find.text('page')), 'one');
    expect(AppSheet.hasShellSheet, isFalse);

    AppSheet.dismissShellSheets();
    await t.pumpAndSettle();
    expect(find.text('one'), findsOneWidget);
  });

  testWidgets('a page opened over a sheet and closed again leaves the page below as the top route', (t) async {
    await _pumpShell(t);
    await _open(t, _tabContext(), 'one');
    _root.currentState!.push(MaterialPageRoute<void>(settings: const RouteSettings(name: '/page'), builder: (_) => const Scaffold(body: Text('page'))));
    await t.pumpAndSettle();
    expect(TopRouteObserver.top.value, '/page');
    _root.currentState!.pop();
    await t.pumpAndSettle();
    expect(TopRouteObserver.top.value, '/');
    expect(find.text('one'), findsOneWidget);
  });
}
