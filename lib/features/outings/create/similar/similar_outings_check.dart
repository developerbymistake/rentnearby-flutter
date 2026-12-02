import 'dart:async';

import 'package:get/get.dart';

import '../../data/outing_errors.dart';
import '../../data/outing_repository.dart';
import '../../models/outing_models.dart';
import '../outing_draft.dart';
import 'similar_rules.dart';

class SimilarFound {
  const SimilarFound(this.query, this.items);

  final SimilarQuery query;
  final List<Outing> items;
}

/// One feed read on Continue of When / Date and time, capped at [wait]; offline, error or slow = no sheet.
class SimilarOutingsCheck {
  SimilarOutingsCheck({required OutingRepository repository, this.wait = defaultWait}) : _repo = repository;

  static const Duration defaultWait = Duration(seconds: 3);

  final OutingRepository _repo;
  final Duration wait;
  final checking = false.obs;
  final Set<String> _answered = {};
  int _seq = 0;

  bool answered(SimilarQuery q) => _answered.contains(q.key);

  void shown(SimilarQuery q) => _answered.add(q.key);

  Future<SimilarFound?> find(OutingDraft draft, DateTime nowLocal) async {
    final q = SimilarRules.queryOf(draft, nowLocal);
    if (q == null || answered(q)) return null;
    final seq = ++_seq;
    checking.value = true;
    try {
      final r = await _repo.feed(all: true, cityKey: q.cityKey, from: q.from, to: q.to, limit: SimilarRules.limit).timeout(wait);
      if (seq != _seq) return null;
      switch (r) {
        case OutingOk<OutingPageOf<Outing>>(:final value):
          final items = SimilarRules.joinable(value.items, q.kind);
          if (items.isEmpty) {
            _answered.add(q.key);
            return null;
          }
          return SimilarFound(q, items);
        case OutingErr<OutingPageOf<Outing>>():
          return null;
      }
    } on TimeoutException {
      return null;
    } catch (_) {
      return null;
    } finally {
      if (seq == _seq) checking.value = false;
    }
  }

  void cancel() {
    _seq++;
    checking.value = false;
  }
}
