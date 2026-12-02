import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no dart file under tool/ imports app internals (package:bakhli)', () {
    final dir = Directory('tool');
    if (!dir.existsSync()) return;
    final bad = dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => f.readAsStringSync().contains('package:bakhli/'))
        .map((f) => f.path.replaceAll(r'\', '/'))
        .toList();
    expect(bad, isEmpty);
  });

  test('the quotation device probe is not in the app repo', () {
    expect(File('tool/quote_probe_main.dart').existsSync(), isFalse);
  });
}
