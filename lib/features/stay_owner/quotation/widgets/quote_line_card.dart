import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../owner_core/ui/owner_ui.dart';
import '../../strings/stay_quote_strings.dart';
import '../../widgets/stay_widgets.dart';
import '../model/quote_draft.dart';
import '../model/quote_money.dart';

abstract final class QuoteText {
  static TextStyle get head => TypeTokens.bodyStrong;
  static TextStyle get body => TypeTokens.body;
  static TextStyle get small => TypeTokens.caption;
  static TextStyle get label => TypeTokens.label;
  static TextStyle get amount => TypeTokens.bodyStrong;
  static TextStyle get total => TypeTokens.title.copyWith(color: DesignColors.primary);
  static TextStyle get error => FieldMessage.errorStyle;
  static TextStyle get hint => FieldMessage.helperStyle;
}

class QuoteCard extends StatelessWidget {
  const QuoteCard({super.key, this.title, this.chip, this.child, this.margin, this.padding, this.requiredMark = false, this.bad = false});

  final bool requiredMark;
  final bool bad;

  final String? title;
  final Widget? chip;
  final Widget? child;
  final EdgeInsets? margin;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin ?? DS.insets(l: 18, t: 12, r: 18),
        padding: padding ?? DS.all(14),
        decoration: BoxDecoration(
          color: DesignColors.surface,
          borderRadius: OwnerUi.radius,
          boxShadow: OwnerUi.shadow,
          border: bad ? Border.all(color: Form3D.error, width: DS.s(1.5)) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null)
              Padding(
                padding: DS.insets(b: 8),
                child: Row(children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text.rich(
                        TextSpan(text: title, children: [if (requiredMark) TextSpan(text: ' *', style: QuoteText.head.copyWith(color: Form3D.error))]),
                        style: QuoteText.head,
                      ),
                    ),
                  ),
                  ?chip,
                ]),
              ),
            ?child,
          ],
        ),
      );
}

class QuoteSumRow extends StatelessWidget {
  const QuoteSumRow({super.key, required this.label, required this.value, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.sym(v: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: strong ? QuoteText.head : QuoteText.body.copyWith(color: Ink3D.sub))),
          Text(value, style: strong ? QuoteText.total : QuoteText.amount),
        ]),
      );
}

class QuoteIconTap extends StatelessWidget {
  const QuoteIconTap({super.key, required this.icon, required this.label, required this.onTap, this.color});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: DS.s(40),
            height: DS.s(40),
            child: Center(
              child: Container(
                width: DS.s(28),
                height: DS.s(28),
                decoration: BoxDecoration(color: StayLook.rowLine, shape: BoxShape.circle),
                child: Icon(icon, size: DS.s(15), color: color ?? Ink3D.sub),
              ),
            ),
          ),
        ),
      );
}

class QuoteLineCard extends StatelessWidget {
  const QuoteLineCard({super.key, required this.line, required this.onEdit, required this.onRemove});

  final QuoteLine line;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Semantics(
        hint: StayQuoteStrings.edit,
        child: InkWell(
          onTap: onEdit,
          child: Container(
            padding: DS.sym(v: 10),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: StayLook.rowLine, width: DS.s(1)))),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line.description, style: QuoteText.head),
                      Gap.v(2),
                      Text(StayQuoteStrings.lineSub(QuoteMoney.inr(line.rate), line.qty, line.nights), style: QuoteText.small),
                    ],
                  ),
                ),
                Gap.h(8),
                Text(QuoteMoney.inr(line.amount), style: QuoteText.amount),
                QuoteIconTap(icon: Icons.close_rounded, label: StayQuoteStrings.remove, onTap: onRemove),
              ],
            ),
          ),
        ),
      );
}

class QuoteChipTap extends StatelessWidget {
  const QuoteChipTap({super.key, required this.label, required this.onTap, this.on = false, this.soft = false});

  final bool soft;

  final String label;
  final VoidCallback? onTap;
  final bool on;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: DS.circular(18),
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: DS.s(40)),
            padding: DS.sym(h: 12),
            decoration: BoxDecoration(
              color: on || soft ? DesignColors.brandTint : DesignColors.surface,
              borderRadius: DS.circular(20),
              border: Border.all(color: on ? DesignColors.brandRoyal : (soft ? Colors.transparent : DesignColors.brandLine), width: DS.s(1.5)),
            ),
            child: Center(widthFactor: 1, heightFactor: 1, child: Text(label, maxLines: 1, style: QuoteText.label.copyWith(color: DesignColors.primary))),
          ),
        ),
      );
}

class QuoteChipLine extends StatelessWidget {
  const QuoteChipLine({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) Gap.h(6), children[i]],
        ]),
      );
}

// An optional part of the form: closed it is one row with its value, a tap opens it and the next tap closes it.
class QuoteFoldRow extends StatelessWidget {
  const QuoteFoldRow({super.key, required this.title, required this.value, required this.open, required this.onTap, required this.child, this.bad = false, this.divider = true});

  final String title;
  final String value;
  final bool open;
  final bool bad;
  final bool divider;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        decoration: divider ? BoxDecoration(border: Border(top: BorderSide(color: StayLook.rowLine, width: DS.s(1)))) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              expanded: open,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: DS.s(48)),
                  child: Padding(
                    padding: DS.sym(v: 8),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(title, style: QuoteText.head),
                            Text(value, maxLines: bad ? 2 : 1, overflow: TextOverflow.ellipsis, style: bad ? QuoteText.error : QuoteText.small),
                          ],
                        ),
                      ),
                      Gap.h(8),
                      Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: DS.s(22), color: DesignColors.primary),
                    ]),
                  ),
                ),
              ),
            ),
            if (open) Padding(padding: DS.insets(b: 10), child: child),
          ],
        ),
      );
}
