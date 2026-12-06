/// Where a misspelt query lands on a name: [distance] edits, at the word that starts at [start] of the folded name.
class TypoMatch {
  const TypoMatch(this.distance, this.start);

  final int distance;
  final int start;
}

/// Spelling tolerance for a city search ('bheem' finds 'Bhimtal'). Pure and on folded text (`SearchFold.fold`): the query is
/// compared with the start of every word of the name, the first letter must agree, and the allowed edits grow with the length.
abstract final class CityTypoMatch {
  static const int minLength = 4;

  static int maxEdits(int queryLength) => queryLength < minLength ? 0 : (queryLength == minLength ? 1 : 2);

  static TypoMatch? of(String foldedName, String foldedQuery) {
    final q = foldedQuery;
    final max = maxEdits(q.length);
    if (max == 0 || foldedName.isEmpty) return null;
    TypoMatch? best;
    for (var s = 0; s < foldedName.length; s++) {
      if (s > 0 && foldedName[s - 1] != ' ') continue;
      if (foldedName[s] != q[0]) continue;
      final rest = foldedName.substring(s);
      for (var len = q.length - 1; len <= q.length + 1; len++) {
        final d = distance(q, rest.substring(0, len.clamp(1, rest.length)));
        if (d <= max && (best == null || d < best.distance)) best = TypoMatch(d, s);
      }
    }
    return best;
  }

  /// Edits (insert, delete, replace, swap of two neighbours) between [a] and [b].
  static int distance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var two = List<int>.filled(b.length + 1, 0);
    var prev = List<int>.generate(b.length + 1, (j) => j);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        var v = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
        if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1] && two[j - 2] + 1 < v) v = two[j - 2] + 1;
        cur[j] = v;
      }
      two = prev;
      prev = cur;
    }
    return prev[b.length];
  }
}
