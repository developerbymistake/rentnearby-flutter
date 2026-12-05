import 'dart:convert';
import 'dart:typed_data';

import '../data/quote_models.dart';
import 'quote_draft.dart';
import 'quote_text_clean.dart';

abstract final class QuoteFingerprint {
  static String of(QuoteDraft d) => sha256Hex(utf8.encode(jsonEncode(content(d))));

  static String? _day(DateTime? v) => v == null ? null : DateTime.utc(v.year, v.month, v.day).toIso8601String().substring(0, 10);

  static Map<String, Object?> content(QuoteDraft d) {
    final proforma = d.kind == QuoteKind.proforma;
    String line(String v, int max) => QuoteTextClean.line(v, max);
    return {
      'kind': d.kind.name,
      'date': _day(d.date),
      'validTill': proforma ? null : _day(d.validTill),
      'guestName': line(d.guestName, QuoteLimits.guestName),
      'guestPhone': line(d.guestPhone, QuoteLimits.guestPhone),
      'bookedBy': line(d.bookedBy, QuoteLimits.bookedBy),
      'checkIn': _day(d.checkIn),
      'checkOut': _day(d.checkOut),
      'adults': d.adults,
      'kids': d.kids,
      'rooms': d.rooms,
      'meal': d.meal.name,
      'lines': [
        for (final l in d.lines) [line(l.description, QuoteLimits.description), l.rate, l.qty, l.nights],
      ],
      'discount': d.discount,
      'gstBp': d.gstBp,
      'payments': [
        if (proforma)
          for (final p in d.payments) [p.kind.name, line(p.label, QuoteLimits.payLabel), _day(p.date), p.amount],
      ],
      'note': QuoteTextClean.block(d.note, QuoteLimits.note),
      'useSavedTerms': d.useSavedTerms,
      'termsText': d.useSavedTerms ? null : QuoteTextClean.block(d.termsText, QuoteLimits.terms),
      'useSavedCancellation': d.useSavedCancellation,
      'cancellationText': d.useSavedCancellation ? null : QuoteTextClean.block(d.cancellationText, QuoteLimits.cancellation),
    };
  }

  // FIPS 180-4 SHA-256; the app has no direct hashing dependency.
  static String sha256Hex(List<int> input) {
    const k = [
      0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, //
      0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
      0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
      0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
      0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
      0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
      0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
      0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ];
    const mask = 0xffffffff;
    int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & mask;

    final blocks = (input.length + 8) ~/ 64 + 1;
    final bytes = Uint8List(blocks * 64)
      ..setAll(0, input)
      ..[input.length] = 0x80;
    final data = ByteData.sublistView(bytes)..setUint64(bytes.length - 8, input.length * 8);

    final h = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
    final w = List<int>.filled(64, 0);
    for (var offset = 0; offset < bytes.length; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = data.getUint32(offset + i * 4);
      }
      for (var i = 16; i < 64; i++) {
        final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & mask;
      }
      var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], j = h[7];
      for (var i = 0; i < 64; i++) {
        final t1 = (j + (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) + ((e & f) ^ ((~e & mask) & g)) + k[i] + w[i]) & mask;
        final t2 = ((rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) + ((a & b) ^ (a & c) ^ (b & c))) & mask;
        j = g;
        g = f;
        f = e;
        e = (d + t1) & mask;
        d = c;
        c = b;
        b = a;
        a = (t1 + t2) & mask;
      }
      final next = [a, b, c, d, e, f, g, j];
      for (var i = 0; i < 8; i++) {
        h[i] = (h[i] + next[i]) & mask;
      }
    }
    return [for (final v in h) v.toRadixString(16).padLeft(8, '0')].join();
  }
}
