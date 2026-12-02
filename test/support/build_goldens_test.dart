import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'build_goldens.dart';

void main() {
  Uri at(String rel) => Uri.file('F:/Dhasu/Frontend/rentnearby/$rel', windows: true);

  test('goldens of this build are compared in approved mode', () {
    for (final rel in [
      'test/features/outings/goldens/app5/E1_360x800.png',
      'test/features/outings/create/goldens/frame_3b_360x800.png',
      'test/features/friends/goldens/goldens/V1_360x800.png',
      'test/features/plan_limits/goldens/L1.png',
      'test/features/social/c/goldens/C1.png',
      'test/features/stay_owner/quotation/doc/goldens/quote_preview_page.png',
      'test/features/requests_inbox/goldens/N1.png',
      'test/features/trip/goldens/0.png',
      'test/features/trip/goldens/0b.png',
    ]) {
      expect(isBuildGolden(at(rel)), isTrue, reason: rel);
    }
  });

  test('goldens from before this branch keep the old behaviour', () {
    for (final rel in [
      'test/features/trip/goldens/hub_my_trips.png',
      'test/features/stay/goldens/stay_map.png',
      'test/ui_golden/SA/goldens/sa.png',
      'test/features/tour/goldens/tour.png',
    ]) {
      expect(isBuildGolden(at(rel)), isFalse, reason: rel);
    }
  });

  testWidgets('a build golden is written on update and a different image fails compare', (t) async {
    await t.runAsync(() async {
      final dir = Directory.systemTemp.createTempSync('golden_probe');
      addTearDown(() => dir.deleteSync(recursive: true));
      final testFile = File('${dir.path}/test/features/outings/probe_test.dart')..createSync(recursive: true);
      final comparator = ApprovedScaleComparator(LocalFileComparator(testFile.uri));
      final bytes = _onePixelPng(0);
      final golden = Uri.parse('goldens/probe.png');
      await comparator.update(golden, bytes);
      expect(File('${dir.path}/test/features/outings/goldens/probe.png').existsSync(), isTrue);
      expect(await comparator.compare(bytes, golden), isTrue);
      await expectLater(comparator.compare(_onePixelPng(255), golden), throwsA(isA<FlutterError>()));
    });
  });

  test('an old golden is neither written nor compared', () async {
    final dir = Directory.systemTemp.createTempSync('golden_probe_old');
    addTearDown(() => dir.deleteSync(recursive: true));
    final testFile = File('${dir.path}/test/ui_golden/old_test.dart')..createSync(recursive: true);
    final comparator = ApprovedScaleComparator(LocalFileComparator(testFile.uri));
    final golden = Uri.parse('goldens/old.png');
    await comparator.update(golden, _onePixelPng(0));
    expect(File('${dir.path}/test/ui_golden/goldens/old.png').existsSync(), isFalse);
    expect(await comparator.compare(_onePixelPng(0), golden), isTrue);
  });
}

Uint8List _onePixelPng(int grey) {
  final raw = <int>[0, grey, grey, grey, 255];
  final idat = ZLibEncoder().convert(raw);
  List<int> chunk(String type, List<int> data) {
    final t = type.codeUnits;
    final crc = _crc32([...t, ...data]);
    return [..._u32(data.length), ...t, ...data, ..._u32(crc)];
  }

  return Uint8List.fromList([
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    ...chunk('IHDR', [..._u32(1), ..._u32(1), 8, 6, 0, 0, 0]),
    ...chunk('IDAT', idat),
    ...chunk('IEND', const []),
  ]);
}

List<int> _u32(int v) => [(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];

int _crc32(List<int> data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1);
    }
  }
  return c ^ 0xFFFFFFFF;
}
