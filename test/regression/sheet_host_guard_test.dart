import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// FIX-4a: one sheet host for the whole app, and no whole-app MediaQuery dependency at the root, the frame or the tab shell.

const _host = 'lib/design/extra/app_sheet.dart';

Map<String, List<String>> _lib() => {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        f.path.replaceAll('\\', '/'): f.readAsLinesSync(),
    };

String _code(String line) {
  final i = line.indexOf('//');
  return i < 0 ? line : line.substring(0, i);
}

void main() {
  final lib = _lib();

  test('every modal bottom sheet opens through AppSheet.show (no raw showModalBottomSheet outside the host)', () {
    final raw = RegExp(r'\bshowModalBottomSheet\s*[<(]');
    final offenders = <String>[
      for (final e in lib.entries)
        if (e.key != _host)
          for (var i = 0; i < e.value.length; i++)
            if (raw.hasMatch(_code(e.value[i]))) '${e.key}:${i + 1}',
    ];
    expect(lib.containsKey(_host), isTrue);
    expect(offenders, isEmpty, reason: 'open sheets with AppSheet.show / Sheet3D.show / SheetFrame.show / showDockSheet');
  });

  test('the root, the width cap and the tab shell read only the MediaQuery parts they need', () {
    int fullReads(String path) => lib[path]!.where((l) => _code(l).contains('MediaQuery.of(')).length;
    expect(fullReads('lib/main.dart'), 0);
    expect(fullReads('lib/screens/main_screen.dart'), 0);
    final frame = lib['lib/config/app_frame.dart']!;
    final capStart = frame.indexWhere((l) => l.contains('static Widget capWidth('));
    final capEnd = frame.indexWhere((l) => l.trim() == '}', capStart);
    expect(frame.sublist(capStart, capEnd).where((l) => l.contains('MediaQuery.of(')), isEmpty);
  });

  test('sheets open above the tab bar: root navigator by default and no caller opts out', () {
    String file(String p) => lib[p]!.join('\n');
    expect(file(_host), contains('bool useRootNavigator = true,'));
    expect(file('lib/design/extra/sheet_frame.dart'), contains('bool useRootNavigator = true,'));
    final optOut = RegExp(r'useRootNavigator:\s*false');
    final offenders = <String>[
      for (final e in lib.entries)
        for (var i = 0; i < e.value.length; i++)
          if (optOut.hasMatch(_code(e.value[i]))) '${e.key}:${i + 1}',
    ];
    expect(offenders, isEmpty);
  });

  test('the sheet entry points forward to the host', () {
    String file(String p) => lib[p]!.join('\n');
    expect(file('lib/design/extra/sheet_3d.dart'), contains('AppSheet.show<T>('));
    expect(file('lib/design/extra/sheet_frame.dart'), contains('AppSheet.show<T>('));
    expect(file('lib/design/extra/dock_inset.dart'), contains('AppSheet.show<T>('));
    expect(file('lib/design/extra/sheet_3d.dart'), isNot(contains('SheetInsets.lift')));
  });
}
