import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// social_strings_c.dart keeps only the Plus strings; the owner-only chat line lives in ChatStrings (mock C4b).
void main() {
  test('UIB2-05: no second owner-only chat line in social_strings_c.dart', () {
    final s = File('lib/features/social/c/social_strings_c.dart').readAsStringSync();
    expect(s.contains('onlyOwnerSends'), isFalse);
    expect(s.contains('in this trip chat'), isFalse);
  });
}
