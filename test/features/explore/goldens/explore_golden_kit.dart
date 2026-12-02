import 'package:bakhli/features/people/widgets/locked_person_card.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class GoldenSize {
  const GoldenSize(this.size, this.text, this.tag);

  final Size size;
  final double text;
  final String tag;

  @override
  String toString() => tag;
}

const GoldenSize phone392 = GoldenSize(Size(392, 800), 1.0, '392');
const GoldenSize small320 = GoldenSize(Size(320, 640), 1.0, '320');
const GoldenSize text13 = GoldenSize(Size(392, 800), 1.3, '392_t13');
const GoldenSize tablet = GoldenSize(Size(800, 1280), 1.0, 'tablet');

const List<GoldenSize> scrollSizes = [phone392, small320, text13];

const Key _phoneRoot = ValueKey('real_phone_root');

String goldenName(String frame, GoldenSize s, {String? extra}) => '${frame}_${extra == null ? '' : '${extra}_'}${s.tag}.png';

Future<void> frameShot(WidgetTester t, String frame, GoldenSize s, {String? extra}) async {
  expect(t.takeException(), isNull, reason: '$frame at $s');
  await expectLater(find.byKey(_phoneRoot), matchesGoldenFile(goldenName(frame, s, extra: extra)));
}

Object? noPhotos(Object? v) {
  const photoKeys = {'photoUrl', 'cardPhotoUrl', 'imageUrl', 'coverUrl'};
  if (v is Map) return <String, dynamic>{for (final e in v.entries) e.key as String: photoKeys.contains(e.key) ? null : noPhotos(e.value)};
  if (v is List) return [for (final x in v) noPhotos(x)];
  return v;
}

Map<String, dynamic> clean(Map<String, dynamic> j) => noPhotos(j) as Map<String, dynamic>;

void expectNoSeeAll() => expect(find.text('See all'), findsNothing, reason: 'round chevron only, never a "See all" text');

void expectPinnedPill(Key pillKey) {
  expect(find.byKey(pillKey), findsOneWidget);
  expect(find.ancestor(of: find.byKey(pillKey), matching: find.byType(Scrollable)), findsNothing, reason: 'the pill sits outside the scroll view');
}

void expectNameOnlyPeopleCards(Iterable<int> ages) {
  final cards = find.byType(PersonPortraitCard);
  for (final e in find.descendant(of: cards, matching: find.byType(Text)).evaluate()) {
    final data = (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? '';
    for (final a in ages) {
      expect(data == '$a' || data.contains(', $a') || data.contains('$a yrs') || data.contains('$a years'), isFalse, reason: 'no age on a people card ("$data")');
    }
  }
  for (final type in const [ElevatedButton, TextButton, OutlinedButton, FilledButton, IconButton]) {
    expect(find.descendant(of: cards, matching: find.byType(type)), findsNothing, reason: 'no $type on a people card');
  }
  expect(find.descendant(of: cards, matching: find.textContaining('friend', findRichText: true)), findsNothing);
  expect(find.descendant(of: cards, matching: find.textContaining('Add', findRichText: true)), findsNothing);
}

void expectLockedCardsNameless() {
  expect(find.descendant(of: find.byType(LockedPersonCard), matching: find.byType(Text)), findsNothing, reason: 'a locked card has no name');
}

Iterable<int> agesOf(List<dynamic> people) => [for (final p in people) if ((p as Map)['age'] is int) p['age'] as int];
