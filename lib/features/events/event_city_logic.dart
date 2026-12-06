import 'dart:math' as math;

import '../../utils/city_search_rank.dart';
import '../../utils/city_typo_match.dart';
import '../../utils/search_fold.dart';
import '../outings/models/outing_models.dart';
import '../trip/models/trip_city_model.dart';

/// One row of the event city list: the city, its straight-line km from the phone (null without a fix) and the letters of
/// the name to colour ([markStart] to [markEnd], none when equal).
class CityHit {
  const CityHit(this.city, {this.km, this.markStart = 0, this.markEnd = 0});

  final TripCityModel city;
  final double? km;
  final int markStart;
  final int markEnd;

  bool get hasMark => markEnd > markStart;
}

class CityLetterGroup {
  const CityLetterGroup(this.letter, this.hits);

  final String letter;
  final List<CityHit> hits;
}

class CityBrowse {
  const CityBrowse({required this.near, required this.groups});

  final List<CityHit> near;
  final List<CityLetterGroup> groups;
}

class CitySearchResult {
  const CitySearchResult({this.didYouMean, this.others = const [], this.matches = const []});

  /// The best spelling match; with it the rest are [others].
  final CityHit? didYouMean;
  final List<CityHit> others;

  /// Plain matches (no typo involved).
  final List<CityHit> matches;

  bool get isEmpty => didYouMean == null && others.isEmpty && matches.isEmpty;
}

/// The event city step on the phone: folded names and km are prepared once for the district list, so a keystroke only scans.
class EventCityLogic {
  EventCityLogic(List<TripCityModel> cities, {GeoPoint? from, this.nearCount = 3})
      : _entries = [
          for (final c in cities)
            _Entry(c, SearchFold.fold(c.name), from == null ? null : km(from.latitude, from.longitude, c.latitude, c.longitude)),
        ];

  final int nearCount;
  final List<_Entry> _entries;

  bool get hasKm => _entries.isNotEmpty && _entries.first.km != null;

  static double km(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLon = rad(lon2 - lon1);
    final a = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.min(1.0, math.sqrt(a)));
  }

  static String kmText(double km) => km < 1 ? '<1 km' : '${km.round()} km';

  CityHit _plain(_Entry e) => CityHit(e.city, km: e.km);

  CityBrowse? _browse;

  CityBrowse browse() => _browse ??= _buildBrowse();

  CityBrowse _buildBrowse() {
    final byName = [..._entries]..sort((a, b) => a.folded.compareTo(b.folded));
    final near = hasKm ? ([..._entries]..sort((a, b) => a.km!.compareTo(b.km!))).take(nearCount).map(_plain).toList() : <CityHit>[];
    final groups = <CityLetterGroup>[];
    for (final e in byName) {
      final first = e.folded.isEmpty ? '#' : e.folded[0].toUpperCase();
      final letter = RegExp('[A-Z]').hasMatch(first) ? first : '#';
      if (groups.isEmpty || groups.last.letter != letter) groups.add(CityLetterGroup(letter, []));
      groups.last.hits.add(_plain(e));
    }
    return CityBrowse(near: near, groups: groups);
  }

  CitySearchResult search(String query) {
    final q = SearchFold.fold(query);
    if (q.isEmpty) return const CitySearchResult();
    final tiered = <(int, _Entry)>[];
    final typos = <(TypoMatch, _Entry)>[];
    for (final e in _entries) {
      final t = CitySearchRank.tier(e.folded, q);
      if (t != CitySearchRank.none) {
        tiered.add((t, e));
        continue;
      }
      final m = CityTypoMatch.of(e.folded, q);
      if (m != null) typos.add((m, e));
    }
    int byKmName(_Entry a, _Entry b) {
      if (a.km != null && b.km != null) {
        final c = a.km!.compareTo(b.km!);
        if (c != 0) return c;
      }
      return a.folded.compareTo(b.folded);
    }

    tiered.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : byKmName(a.$2, b.$2));
    typos.sort((a, b) => a.$1.distance != b.$1.distance ? a.$1.distance.compareTo(b.$1.distance) : byKmName(a.$2, b.$2));
    final plain = [for (final (t, e) in tiered) _marked(e, q, _tierStart(e.folded, q, t), q.length)];
    final fuzzy = [for (final (m, e) in typos) _marked(e, q, m.start, _common(e.folded, m.start, q))];
    if (plain.isNotEmpty) return CitySearchResult(matches: plain, others: fuzzy);
    if (fuzzy.isEmpty) return const CitySearchResult();
    return CitySearchResult(didYouMean: fuzzy.first, others: fuzzy.skip(1).toList());
  }

  static int _tierStart(String folded, String q, int tier) => switch (tier) {
        CitySearchRank.exact || CitySearchRank.prefix => 0,
        CitySearchRank.wordPrefix => folded.indexOf(' $q') + 1,
        _ => folded.indexOf(q),
      };

  static int _common(String folded, int start, String q) {
    var n = 0;
    while (start + n < folded.length && n < q.length && folded[start + n] == q[n]) {
      n++;
    }
    return n;
  }

  // Marks only when the folded name keeps the letters of the shown name one to one.
  CityHit _marked(_Entry e, String q, int start, int length) {
    final ok = e.folded.length == e.city.name.length && start >= 0 && length > 0;
    return CityHit(e.city, km: e.km, markStart: ok ? start : 0, markEnd: ok ? math.min(start + length, e.folded.length) : 0);
  }
}

class _Entry {
  const _Entry(this.city, this.folded, this.km);

  final TripCityModel city;
  final String folded;
  final double? km;
}
