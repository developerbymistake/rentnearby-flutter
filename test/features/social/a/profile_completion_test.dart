import 'package:bakhli/features/social/a/profile/profile_completion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Set<ProfileField> f({bool photo = false, String about = '', int interests = 0, int skills = 0, int places = 0, String? home}) =>
      ProfileCompletion.filled(hasPhoto: photo, about: about, interests: interests, skills: skills, places: places, homeCity: home);

  test('weights add up to 100 with the base', () {
    expect(ProfileCompletion.base + ProfileCompletion.weight.values.fold<int>(0, (a, b) => a + b), 100);
  });

  test('empty profile = the base (name, gender, birth date)', () {
    expect(ProfileCompletion.percent(f()), 20);
  });

  test('each field adds its own weight once filled', () {
    expect(ProfileCompletion.percent(f(photo: true)), 40);
    expect(ProfileCompletion.percent(f(about: 'Hi')), 35);
    expect(ProfileCompletion.percent(f(about: '   ')), 20, reason: 'blank About does not count');
    expect(ProfileCompletion.percent(f(interests: 2)), 30);
    expect(ProfileCompletion.percent(f(skills: 1)), 30);
    expect(ProfileCompletion.percent(f(places: 3)), 35);
    expect(ProfileCompletion.percent(f(home: 'Noida')), 30);
    expect(ProfileCompletion.percent(f(home: ' ')), 20);
  });

  test('the mock example: interests and places only = 45%; everything = 100%', () {
    expect(ProfileCompletion.percent(f(interests: 3, places: 1)), 45);
    expect(ProfileCompletion.percent(f(photo: true, about: 'x', interests: 2, skills: 2, places: 1, home: 'Delhi')), 100);
  });
}
