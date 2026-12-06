import 'dart:collection';
import 'dart:math' as math;

import '../models/chat_models.dart';

/// Which seqs of one room the thread truly has. Everything up to [contiguousSeq] is known (shown, or invisible to this person);
/// a message above a hole is held back until the hole is filled, never shown out of order.
class SeqWindow {
  SeqWindow({int contiguous = 0}) : _contiguous = contiguous;

  int _contiguous;
  final SplayTreeMap<int, ChatMessageModel> _held = SplayTreeMap();

  int get contiguousSeq => _contiguous;

  int get maxSeq => _held.isEmpty ? _contiguous : math.max(_contiguous, _held.lastKey()!);

  bool get hasHole => _held.isNotEmpty;

  bool covers(int seq) => seq <= _contiguous;

  /// One live message (event, ack). Returns what became visible, in seq order; empty when it is old or held behind a hole.
  List<ChatMessageModel> apply(ChatMessageModel m) {
    if (m.seq <= 0 || m.seq <= _contiguous) return const [];
    if (m.seq != _contiguous + 1) {
      _held.putIfAbsent(m.seq, () => m);
      return const [];
    }
    final out = <ChatMessageModel>[m];
    _contiguous = m.seq;
    _held.remove(m.seq);
    _chain(out);
    return out;
  }

  /// A server page that is authoritative up to [upTo]: seqs it does not list are invisible to this person.
  List<ChatMessageModel> applyPage(Iterable<ChatMessageModel> page, {int upTo = 0}) {
    final fresh = page.where((m) => m.seq > _contiguous).toList()..sort((a, b) => a.seq.compareTo(b.seq));
    final out = <ChatMessageModel>[];
    var top = math.max(upTo, _contiguous);
    for (final m in fresh) {
      if (out.isNotEmpty && out.last.seq == m.seq) continue;
      out.add(m);
      top = math.max(top, m.seq);
    }
    _contiguous = top;
    _held.removeWhere((seq, _) => seq <= _contiguous);
    _chain(out);
    return out;
  }

  void _chain(List<ChatMessageModel> out) {
    while (_held.isNotEmpty && _held.firstKey()! == _contiguous + 1) {
      final next = _held.remove(_held.firstKey())!;
      out.add(next);
      _contiguous = next.seq;
    }
  }
}
