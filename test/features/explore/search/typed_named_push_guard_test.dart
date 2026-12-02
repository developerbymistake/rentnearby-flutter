import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// GetX builds every named route as GetPageRoute<dynamic>, so a named push typed with anything but void/dynamic throws
// "GetPageRoute<dynamic> is not a subtype of Route<X?>?" and the page never opens (X1-01).

const _untyped = {'void', 'dynamic', 'Object?', 'T'};

String _code(String line) {
  final i = line.indexOf('//');
  return i < 0 ? line : line.substring(0, i);
}

void main() {
  final files = {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
      f.path.replaceAll('\\', '/'): f.readAsLinesSync(),
  };

  test('no Get.toNamed and no named-route opener is pushed with a result type other than void/dynamic', () {
    final push = RegExp(r'Get\.(?:toNamed|offNamed|offAndToNamed)<([^>]+)>');
    final opener = RegExp(r'\b(?:ExploreNav|OutingNav|SocialRoutes)\.\w+<([^>]+)>\(');
    final offenders = <String>[
      for (final e in files.entries)
        for (var i = 0; i < e.value.length; i++)
          for (final m in [...push.allMatches(_code(e.value[i])), ...opener.allMatches(_code(e.value[i]))])
            if (!_untyped.contains(m.group(1)!.trim())) '${e.key}:${i + 1} <${m.group(1)}>',
    ];
    expect(offenders, isEmpty, reason: 'push untyped and type-check the popped result at the call site');
  });

  test('ExploreNav openers are untyped', () {
    final nav = files['lib/features/explore/explore_nav.dart']!.join('\n');
    expect(RegExp(r'Get\.toNamed<T>').hasMatch(nav), isFalse);
    expect(RegExp(r'static Future<T\?>\?').hasMatch(nav), isFalse);
  });
}
