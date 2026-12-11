import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'social_test_support.dart';

void main() {
  test('SocialPerson parses and falls back to the first letter for initial', () {
    final p = SocialPerson.fromJson({'userId': 'u1', 'name': 'kavya sharma', 'username': 'Bakhli#1', 'photoUrl': '  ', 'initial': ''});
    expect(p.userId, 'u1');
    expect(p.initial, 'K');
    expect(p.photoUrl, isNull);
    expect(p.shortName, 'kavya S.');
    expect(p.asBuddyPerson.userId, 'u1');
    expect(p.gender, '');
    expect(SocialPerson.fromJson({'userId': 'u2', 'name': 'Aman', 'gender': 'Male'}).gender, 'Male');
  });

  test('every model survives an empty or wrong-typed map', () {
    expect(SocialPerson.fromJson(const {}).name, '');
    expect(ChatUnread.fromJson(const {'total': 4}).total, 4);
    expect(SocialCatalogData.fromJson(null).interests, isEmpty);
    expect(MyProfile.fromJson(const {}).messagePolicy, 'Everyone');
    expect(TravellerProfile.fromJson(const {}).privateLocked, isFalse);
    final p = TravellerProfile.fromJson(const {
      'photos': [
        {'position': 1, 'url': 'https://x.test/1.jpg'},
        {'position': 2, 'url': ''},
        {'position': 3, 'url': 'https://x.test/3.jpg'},
      ],
      'verified': true,
      'languages': ['Hindi'],
    });
    expect(p.photos, ['https://x.test/1.jpg', 'https://x.test/3.jpg']);
    expect(p.verified, isTrue);
    expect(p.languages, ['Hindi']);
    final none = TravellerProfile.fromJson(const {});
    expect(none.photos, isEmpty);
    expect(none.verified, isFalse);
    expect(none.languages, isNull);
    expect(SocialMe.fromJson(const {}).profile, isNull);
  });

  test('SocialMe reads guidelinesAccepted from the answer, null when the server says nothing', () {
    expect(SocialMe.fromJson(socialMeJson(profile: myProfileJson())).guidelinesAccepted, isNull);
    expect(SocialMe.fromJson(socialMeJson(profile: myProfileJson(), guidelinesAccepted: false)).guidelinesAccepted, isFalse);
    expect(SocialMe.fromJson(socialMeJson(profile: myProfileJson(), guidelinesAccepted: true)).guidelinesAccepted, isTrue);
    expect(SocialMe.fromJson(socialMeJson(profile: {...myProfileJson(), 'guidelinesAccepted': true})).guidelinesAccepted, isTrue);
    final me = SocialMe.fromJson(socialMeJson(profile: myProfileJson(), guidelinesAccepted: false));
    expect(me.copyWith(chatUnread: ChatUnread.zero).guidelinesAccepted, isFalse);
    expect(me.copyWith(guidelinesAccepted: true).guidelinesAccepted, isTrue);
  });

  test('SocialMe reads and keeps the own district for the events header', () {
    expect(SocialMe.fromJson(const {}).eventDistrict, isNull);
    expect(SocialMe.fromJson(const {'eventDistrict': null}).eventDistrict, isNull);
    final me = SocialMe.fromJson(const {'eventDistrict': {'id': 'd1', 'name': 'Nainital'}});
    expect(me.eventDistrict!.name, 'Nainital');
    expect(me.copyWith(guidelinesAccepted: true).eventDistrict!.id, 'd1');
  });

  test('SocialMe reads profile, counts and catalog', () {
    final me = SocialMe.fromJson(socialMeJson(profile: myProfileJson()));
    expect(me.profile!.birthYear, 1998);
    expect(me.chatUnread.requests, 2);
    expect(me.catalog.skills, contains('First aid'));
  });

  test('LimitUse never reports a negative left', () {
    const u = LimitUse(limit: 1, used: 3);
    expect(u.left, 0);
    expect(u.reached, isTrue);
  });

  test('MyProfile reads the name lock date (nameChangeAllowedAt or nextAllowedAt) and tells when it is locked', () {
    final now = DateTime.utc(2026, 11, 27, 12);
    final a = MyProfile.fromJson(const {'nameChangeAllowedAt': '2026-12-11T00:00:00Z'});
    expect(a.nameChangeAllowedAt, DateTime.utc(2026, 12, 11));
    expect(a.nameLockedAt(now), isTrue);
    expect(a.nameLockedAt(DateTime.utc(2026, 12, 12)), isFalse);
    expect(MyProfile.fromJson(const {'nextAllowedAt': '2026-12-11T00:00:00Z'}).nameChangeAllowedAt, DateTime.utc(2026, 12, 11));
    final none = MyProfile.fromJson(const {});
    expect(none.nameChangeAllowedAt, isNull);
    expect(none.nameLockedAt(now), isFalse);
    final locked = none.withNameChangeAllowedAt(DateTime.utc(2026, 12, 1));
    expect(locked.nameLockedAt(now), isTrue);
    expect(locked.messagePolicy, none.messagePolicy);
  });

  test('a profile without birth month, about or languages (null or absent) reads as empty', () {
    for (final json in [
      <String, dynamic>{'userId': 'u', 'name': 'Asha', 'gender': 'Female'},
      <String, dynamic>{'userId': 'u', 'name': 'Asha', 'gender': 'Female', 'birthMonth': null, 'birthYear': null, 'about': null, 'languages': null, 'age': null},
    ]) {
      final me = MyProfile.fromJson(json);
      expect((me.birthMonth, me.birthYear, me.about), (0, 0, ''));
      expect(me.languages, isEmpty);
      final other = TravellerProfile.fromJson(json);
      expect(other.about, '');
      expect(other.languages ?? const [], isEmpty);
    }
  });
}
