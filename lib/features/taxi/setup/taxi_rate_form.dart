import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../design/design.dart';
import '../../trip/trip_strings_a3.dart';
import '../guest/v2/taxi_rate_strings.dart';
import '../models/taxi_owner_model.dart';
import 'taxi_onboarding_look.dart';
import 'taxi_rate_rules.dart';

enum TaxiRateRing { rate, km }

class TaxiRateFormController extends ChangeNotifier {
  final cardKey = GlobalKey();
  final rateCtrl = TextEditingController();
  final kmCtrl = TextEditingController();
  TaxiRateRing? ring;
  String _storedRate = '';
  String _storedKm = '';
  bool editable = true;
  bool _disposed = false;

  String get storedRate => _storedRate;
  String get storedKm => _storedKm;
  bool get stored => _storedRate.isNotEmpty && _storedKm.isNotEmpty;
  bool get dirty => rateCtrl.text.trim() != _storedRate || kmCtrl.text.trim() != _storedKm;
  int get dayRate => int.parse(rateCtrl.text.trim());
  int get kmPerDay => int.parse(kmCtrl.text.trim());

  void seed(TaxiOwnerModel? t) {
    _storedRate = '${t?.localDayRate ?? ''}';
    _storedKm = '${t?.localDayKm ?? ''}';
    editable = t?.canEditSetup ?? true;
    rateCtrl.text = _storedRate;
    kmCtrl.text = _storedKm;
    _notify();
  }

  String? check() {
    final error = TaxiRateRules.validate(rateCtrl.text, kmCtrl.text);
    if (error != null) mark();
    return error;
  }

  void mark() {
    ring = TaxiRateRules.rateError(rateCtrl.text) != null ? TaxiRateRing.rate : TaxiRateRing.km;
    _notify();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = cardKey.currentContext;
      if (ctx != null && ctx.mounted) Scrollable.ensureVisible(ctx, alignment: 0.1, duration: const Duration(milliseconds: 250));
    });
  }

  void clearRing(TaxiRateRing r) {
    if (ring == r) ring = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    rateCtrl.dispose();
    kmCtrl.dispose();
    super.dispose();
  }
}

class TaxiLocalRateCard extends StatelessWidget {
  const TaxiLocalRateCard({super.key, required this.controller, required this.tone, this.flat = false});
  final TaxiRateFormController controller;
  final ListingTone tone;
  final bool flat;

  // Label above each control (onboarding page and the Routes and fares card).
  Widget _onboardingFields(TaxiRateFormController c, {String note = 'Travellers see this rate.'}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const OnbLabel(TripStringsA3.driverRateLabel, required: true, top: false),
        TaxiObField(
          bad: c.ring == TaxiRateRing.rate,
          input: TaxiObInput(
            controller: c.rateCtrl,
            hint: 'e.g. 2500',
            prefix: '₹',
            readOnly: !c.editable,
            keyboardType: TextInputType.number,
            formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
            onChanged: (_) => c.clearRing(TaxiRateRing.rate),
          ),
        ),
        const OnbLabel(TaxiRateStrings.kmLabel, required: true),
        TaxiObField(
          bad: c.ring == TaxiRateRing.km,
          input: TaxiObInput(
            controller: c.kmCtrl,
            hint: 'e.g. 120',
            suffix: 'km',
            readOnly: !c.editable,
            keyboardType: TextInputType.number,
            formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
            onChanged: (_) => c.clearRing(TaxiRateRing.km),
          ),
        ),
        TaxiObHint(note),
      ]);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final c = controller;
          if (flat) return KeyedSubtree(key: c.cardKey, child: _onboardingFields(c));
          return PlainCard(
            key: c.cardKey,
            padding: DS.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(header: true, child: Text('Local sightseeing', style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
              Padding(padding: DS.insets(t: 2, b: 12), child: Text(TaxiRateStrings.neededToList, style: FieldMessage.helperStyle)),
              _onboardingFields(c, note: 'Travellers see this rate. You can quote a different fare for a trip after you read the itinerary.'),
            ]),
          );
        },
      );
}
