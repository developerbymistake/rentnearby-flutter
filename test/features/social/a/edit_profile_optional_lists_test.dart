import 'package:bakhli/features/social/a/edit/edit_profile_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../shared/social_test_support.dart';

// Edit profile (BE-9): interests, skills and places are optional; Save is not blocked by an empty list.
EditProfileController _make() {
  final c = EditProfileController();
  Get.put(c);
  c.seed(MyProfile.fromJson({...myProfileJson(), 'about': 'Hills over beaches.', 'interests': <String>[], 'skills': <String>[], 'places': <String>[]}));
  return c;
}

void main() {
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
    installServer();
  });
  tearDown(Get.reset);

  test('all three lists empty is valid and Save works on another change', () {
    final c = _make();
    expect(c.valid, isTrue);
    c.about.value = 'Weekend trekker.';
    expect(c.canSave, isTrue);
  });

  test('clearing filled lists sends empty arrays', () {
    final c = _make();
    c.seed(MyProfile.fromJson({...myProfileJson(), 'interests': ['Mountains', 'Treks'], 'skills': ['Cook', 'Driver'], 'places': ['Rishikesh']}));
    c.interests.clear();
    c.skills.clear();
    c.places.clear();
    expect(c.valid, isTrue);
    final body = c.changedBody();
    expect(body['interests'], isEmpty);
    expect(body['skills'], isEmpty);
    expect(body['places'], isEmpty);
  });

  test('a filled list keeps its range: 1 interest or 1 skill blocks Save, 1 place is fine', () {
    final c = _make();
    c.toggleInterest('Mountains');
    expect(c.valid, isFalse);
    c.toggleInterest('Treks');
    expect(c.valid, isTrue);
    c.toggleSkill('Cook');
    expect(c.valid, isFalse);
    c.toggleSkill('Driver');
    c.addPlace('Rishikesh');
    expect(c.valid, isTrue);
  });
}
