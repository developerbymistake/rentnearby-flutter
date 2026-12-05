import 'dart:convert';

import 'package:bakhli/features/stay_owner/quotation/model/quote_draft.dart';
import 'package:bakhli/features/stay_owner/quotation/model/quote_fingerprint.dart';
import 'package:bakhli/features/stay_owner/quotation/data/quote_models.dart';
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';

import 'quote_fakes.dart';

void main() {
  test('sha256Hex matches package:crypto around every block boundary and for non-ASCII text', () {
    for (var n = 0; n <= 200; n++) {
      final bytes = [for (var i = 0; i < n; i++) (i * 31 + n) & 0xff];
      expect(QuoteFingerprint.sha256Hex(bytes), sha256.convert(bytes).toString(), reason: '$n bytes');
    }
    final big = utf8.encode('कमरा ₹ Naini ' * 700);
    expect(QuoteFingerprint.sha256Hex(big), sha256.convert(big).toString());
    expect(QuoteFingerprint.sha256Hex(utf8.encode('abc')), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
  });

  final base = sampleDraft();
  final of = QuoteFingerprint.of(base);

  test('stable across a save and reload; design, ids, reservations and timestamps do not count', () {
    expect(QuoteFingerprint.of(QuoteDraft.fromJson(jsonDecode(jsonEncode(base.toJson())) as Map<String, dynamic>)), of);
    final reservation = QuoteReservation(number: 1, display: 'Q-0001', issuedAt: DateTime(2026), freeUntil: DateTime(2026), freeLeft: 0, businessName: 'B');
    for (final same in [
      base.copyWith(template: 'modern'),
      base.copyWith(updatedAt: DateTime(2027)),
      base.copyWith(enquiryId: 'e1'),
      base.withReservation(QuoteKind.quotation, reservation),
      base.copyWith(guestName: '  ${base.guestName}  '),
      base.copyWith(lines: [for (final l in base.lines) QuoteLine(id: 'x${l.id}', description: l.description, rate: l.rate, qty: l.qty, nights: l.nights)]),
      base.copyWith(termsText: 'unused while the saved terms are on'),
    ]) {
      expect(QuoteFingerprint.of(same), of);
    }
  });

  test('every printed field counts', () {
    final l = base.lines.first;
    final changed = <String, QuoteDraft>{
      'kind': base.copyWith(kind: QuoteKind.proforma),
      'date': base.copyWith(date: DateTime(2027, 1, 1)),
      'validTill': base.copyWith(validTill: DateTime(2027, 1, 1)),
      'guestName': base.copyWith(guestName: 'Other'),
      'guestPhone': base.copyWith(guestPhone: '1'),
      'bookedBy': base.copyWith(bookedBy: 'x'),
      'checkIn': base.copyWith(checkIn: DateTime(2026, 11, 22)),
      'checkOut': base.copyWith(checkOut: DateTime(2026, 11, 27)),
      'adults': base.copyWith(adults: 3),
      'kids': base.copyWith(kids: 5),
      'rooms': base.copyWith(rooms: 1),
      'meal': base.copyWith(meal: QuoteMeal.ep),
      'description': base.copyWith(lines: [l.copyWith(description: 'Suite'), ...base.lines.skip(1)]),
      'rate': base.copyWith(lines: [l.copyWith(rate: l.rate + 1), ...base.lines.skip(1)]),
      'qty': base.copyWith(lines: [l.copyWith(qty: l.qty + 1), ...base.lines.skip(1)]),
      'nights': base.copyWith(lines: [l.copyWith(nights: l.nights + 1), ...base.lines.skip(1)]),
      'discount': base.copyWith(discount: base.discount + 1),
      'gstBp': base.copyWith(gstBp: 1200),
      'note': base.copyWith(note: 'Bring ID'),
      'terms': base.copyWith(useSavedTerms: false, termsText: 'Mine'),
      'cancellation': base.copyWith(useSavedCancellation: false, cancellationText: 'None'),
    };
    for (final e in changed.entries) {
      expect(QuoteFingerprint.of(e.value), isNot(of), reason: e.key);
    }
    final proforma = base.copyWith(kind: QuoteKind.proforma);
    final paid = proforma.copyWith(payments: [QuotePayment(id: 'p', kind: QuotePayKind.cash, label: 'Advance', date: DateTime(2026, 11, 12), amount: 100)]);
    expect(QuoteFingerprint.of(paid), isNot(QuoteFingerprint.of(proforma)));
  });
}
