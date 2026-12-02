import 'dart:io';

import 'package:bakhli/features/stay/models/stay_detail_model.dart';
import 'package:bakhli/features/stay/models/stay_owner_model.dart';
import 'package:flutter_test/flutter_test.dart';

// Owner decision 4 (2026-12-02): Vehicle access and Host lives here are dropped from the stay everywhere.
void main() {
  final banned = RegExp(r'vehicleAccess|hostLivesHere|vehicle access|host lives here', caseSensitive: false);

  test('no file under lib names vehicle access or host lives here', () {
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (banned.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty);
  });

  test('stay detail and owner models still parse a payload that carries the old keys', () {
    final detail = StayDetailModel.fromJson({
      'id': 's1',
      'userId': 'o1',
      'name': 'Deodar Cottage',
      'vehicleAccess': 'CarToGate',
      'hostLivesHere': true,
      'facilities': ['HotWater'],
      'photos': <String>[],
      'rooms': <dynamic>[],
      'createdAt': '2026-12-01T00:00:00Z',
    });
    expect(detail.name, 'Deodar Cottage');
    expect(detail.facilities, ['HotWater']);

    final owner = StayOwnerModel.fromJson({
      'id': 's1',
      'status': 'Draft',
      'name': 'Deodar Cottage',
      'vehicleAccess': 'CarToGate',
      'hostLivesHere': true,
      'facilities': ['HotWater'],
    });
    expect(owner.name, 'Deodar Cottage');
    expect(owner.facilities, ['HotWater']);
  });
}
