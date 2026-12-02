import 'package:bakhli/features/social/shared/social_formats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('short name', () {
    expect(SocialFormats.shortName('Kavya Sharma'), 'Kavya S.');
    expect(SocialFormats.shortName('Kavya'), 'Kavya');
    expect(SocialFormats.shortName('  '), '');
  });

  test('maskPhone keeps the first two and last two digits', () {
    expect(SocialFormats.maskPhone('9897012345'), '98xxxxxx45');
    expect(SocialFormats.maskPhone('9876543210'), '98xxxxxx10');
    expect(SocialFormats.maskPhone('1234'), '1234');
    expect(SocialFormats.maskPhone(''), '');
  });

  test('dayMonth gives day and short month in local time', () {
    final d = DateTime(2026, 12, 11, 12);
    expect(SocialFormats.dayMonth(d), '11 Dec');
    expect(SocialFormats.dayMonth(DateTime(2026, 1, 3, 12)), '3 Jan');
  });
}
