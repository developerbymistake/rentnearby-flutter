import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../owner_core/look/owner_look.dart';
import '../../../owner_core/strings/owner_shared_strings.dart';
import '../../strings/stay_quote_setup_strings.dart';
import '../../strings/stay_quote_terms_strings.dart';
import '../../calendar/widgets/stay_calendar_widgets.dart';
import '../../widgets/stay_widgets.dart';
import '../controllers/quote_hub_controller.dart';

// Mock Q0: shown once before the first quotation; Continue only after the tick; never dismissed by a tap outside.
class QuoteTermsSheet extends StatefulWidget {
  const QuoteTermsSheet({super.key, this.hub, this.acceptedAt});

  final QuoteHubController? hub;
  final DateTime? acceptedAt;

  bool get readOnly => hub == null;

  static Future<bool> ask(BuildContext context, QuoteHubController hub) async {
    final ok = await SheetFrame.show<bool>(context, isDismissible: false, builder: (_) => QuoteTermsSheet(hub: hub));
    return ok == true;
  }

  static Future<void> reRead(BuildContext context, DateTime? acceptedAt) =>
      SheetFrame.show<void>(context, builder: (_) => QuoteTermsSheet(acceptedAt: acceptedAt));

  static String dateText(DateTime d) {
    final l = d.toLocal();
    return '${OwnerSharedStrings.dayMonth(l)} ${l.year}';
  }

  @override
  State<QuoteTermsSheet> createState() => _QuoteTermsSheetState();
}

class _QuoteTermsSheetState extends State<QuoteTermsSheet> {
  bool _ticked = false;

  ListingTone get _tone => OwnerLook.blue.tone;

  Future<void> _continue() async {
    final hub = widget.hub;
    if (hub == null || !_ticked) return;
    final ok = await hub.acceptTerms();
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  Widget _lines() => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in QuoteTermsStrings.lines) ...[
            Divider(height: DS.s(1), thickness: DS.s(1), color: StayLook.rowLine),
            Padding(
              padding: DS.sym(v: 10),
              child: Text(line, style: FieldMessage.helperStyle.copyWith(color: Ink3D.body, height: 1.45)),
            ),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    final hub = widget.hub;
    if (hub == null) {
      final at = widget.acceptedAt;
      return SheetFrame(
        tone: _tone,
        title: QuoteTermsStrings.reReadTitle,
        subtitle: at == null ? null : QuoteSetupStrings.agreedOn(QuoteTermsSheet.dateText(at)),
        footer: StayLineButton(label: QuoteTermsStrings.close, onTap: () => Navigator.of(context).pop()),
        child: Padding(padding: DS.insets(t: 12, b: 8), child: _lines()),
      );
    }
    return SheetFrame(
        tone: _tone,
        title: QuoteTermsStrings.title,
        subtitle: QuoteTermsStrings.subtitle,
        showClose: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Gap.v(12),
            _lines(),
            Gap.v(6),
            Container(
              padding: DS.sym(h: 14, v: 4),
              decoration: BoxDecoration(borderRadius: DS.circular(18), border: Border.all(color: DesignColors.border, width: DS.s(1))),
              child: CheckRow(tone: _tone, value: _ticked, onChanged: (v) => setState(() => _ticked = v), label: QuoteTermsStrings.agree),
            ),
            Gap.v(6),
            Obx(() => GradientPillButton(
                  tone: _tone,
                  label: QuoteTermsStrings.continueLabel,
                  loading: hub.accepting.value,
                  enabled: _ticked && !hub.accepting.value,
                  onTap: _ticked ? _continue : null,
                )),
            Gap.v(10),
            Text(QuoteTermsStrings.readAgain, textAlign: TextAlign.center, style: FieldMessage.helperStyle),
            Gap.v(8),
          ],
        ),
    );
  }
}
