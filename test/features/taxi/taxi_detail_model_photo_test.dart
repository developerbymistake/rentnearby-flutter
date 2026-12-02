import 'package:bakhli/config/app_constants.dart';
import 'package:bakhli/features/taxi/models/taxi_detail_model.dart';
import 'package:bakhli/features/taxi/taxi_option_sets.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _taxi([Map<String, dynamic> extra = const {}]) => {
      'id': 't1',
      'driverName': 'Rakesh Singh',
      'vehicleTypeName': 'Sedan',
      'plateDisplay': 'UK04',
      'createdAt': '2026-11-01T00:00:00Z',
      ...extra,
    };

void main() {
  test('displayPhotoUrl: valid absolute and relative urls parse', () {
    expect(TaxiDetailModel.fromJson(_taxi({'displayPhotoUrl': 'https://res.cloudinary.com/d.jpg'})).displayPhotoUrl, 'https://res.cloudinary.com/d.jpg');
    expect(TaxiDetailModel.fromJson(_taxi({'displayPhotoUrl': '/uploads/d.jpg'})).displayPhotoUrl, '${AppConstants.serverUrl}/uploads/d.jpg');
  });

  test('displayPhotoUrl: missing, null, empty, number and junk are null', () {
    expect(TaxiDetailModel.fromJson(_taxi()).displayPhotoUrl, isNull);
    for (final bad in <Object?>[null, '', 'x', 12, true]) {
      expect(TaxiDetailModel.fromJson(_taxi({'displayPhotoUrl': bad})).displayPhotoUrl, isNull, reason: '$bad');
    }
  });

  test('a payload that still carries platePhotoUrl parses and the plate photo is never exposed', () {
    final m = TaxiDetailModel.fromJson(_taxi({'platePhotoUrl': 'https://x/plate.jpg'}));
    expect(m.displayPhotoUrl, isNull);
    expect(m.driverName, 'Rakesh Singh');
    expect(() => (m as dynamic).platePhotoUrl, throwsNoSuchMethodError);
  });

  group('photos (owner decision 5: travellers see every taxi photo)', () {
    const a = 'https://res.cloudinary.com/x/a.jpg';
    const b = 'https://res.cloudinary.com/x/b.jpg';
    const c = 'https://res.cloudinary.com/x/c.jpg';
    const d = 'https://res.cloudinary.com/x/d.jpg';
    List<Map<String, Object?>> list(List<String> urls) => [for (final (i, u) in urls.indexed) {'id': 'p$i', 'url': u}];

    test('the full ordered set parses, cover first', () {
      final m = TaxiDetailModel.fromJson(_taxi({'displayPhotoUrl': a, 'displayPhotos': list([a, b, c, d])}));
      expect(m.photos, [a, b, c, d]);
    });

    test('the cover leads even when the list order disagrees, no duplicates', () {
      final m = TaxiDetailModel.fromJson(_taxi({'displayPhotoUrl': c, 'displayPhotos': list([a, b, c])}));
      expect(m.photos, [c, a, b]);
    });

    test('an old payload with only the cover gives one photo; none gives an empty list', () {
      expect(TaxiDetailModel.fromJson(_taxi({'displayPhotoUrl': a})).photos, [a]);
      expect(TaxiDetailModel.fromJson(_taxi()).photos, isEmpty);
      expect(TaxiDetailModel.fromJson(_taxi({'displayPhotos': <Object>[]})).photos, isEmpty);
    });

    test('junk entries are dropped and the list is capped at the photo limit (4)', () {
      expect(TaxiOptionSets.maxPhotos, 4);
      final m = TaxiDetailModel.fromJson(_taxi({
        'displayPhotoUrl': a,
        'displayPhotos': [
          ...list([a, b]),
          {'id': '', 'url': c},
          {'id': 'x', 'url': 'not a url'},
          42,
          ...list([c, d, 'https://res.cloudinary.com/x/e.jpg']),
        ],
      }));
      expect(m.photos, [a, b, c, d]);
    });

    test('the plate photo never enters the gallery', () {
      final m = TaxiDetailModel.fromJson(_taxi({'platePhotoUrl': 'https://x/plate.jpg', 'displayPhotos': list([a])}));
      expect(m.photos, [a]);
    });
  });
}
