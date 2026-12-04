import 'dart:math' as math;

import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/sheet_close_button.dart';
import 'package:bakhli/design/extra/taxi_status_look.dart';
import 'package:bakhli/design/extra/trip_plan_look.dart';
import 'package:flutter/material.dart';

import '../../../taxi_driver/strings/taxi_work_strings.dart';
import '../../../trip/widgets/taxi_status/taxi_reason_sheet.dart';
import '../models/driver_request_models.dart';

enum DriverWithdrawKind { request, booking }

class DriverWithdrawSheet extends StatefulWidget {
  const DriverWithdrawSheet({super.key, this.kind = DriverWithdrawKind.booking, this.travellerName = '', this.range = ''});

  final DriverWithdrawKind kind;
  final String travellerName;
  final String range;

  // o_tx_37 B: before selection.
  static const List<ReasonChip> requestReasons = [ReasonChip.changedPlan, ReasonChip.vehicleIssue, ReasonChip.priceNotAgreed, ReasonChip.other];

  // o_tx_38 B: a booking.
  static const List<ReasonChip> bookingReasons = [
    ReasonChip.changedPlan,
    ReasonChip.notReachable,
    ReasonChip.priceNotAgreed,
    ReasonChip.vehicleIssue,
    ReasonChip.other,
  ];

  static String labelOf(ReasonChip c) => switch (c) {
        ReasonChip.changedPlan => TaxiWorkStrings.changedPlan,
        ReasonChip.notReachable => TaxiWorkStrings.notReachable,
        ReasonChip.priceNotAgreed => TaxiWorkStrings.priceNotAgreed,
        ReasonChip.vehicleIssue => TaxiWorkStrings.vehicleIssue,
        _ => TaxiWorkStrings.other,
      };

  static Future<ReasonChip?> show(
    BuildContext context, {
    DriverWithdrawKind kind = DriverWithdrawKind.booking,
    String travellerName = '',
    String range = '',
  }) =>
      TaxiReasonSheet.show<ReasonChip>(context, DriverWithdrawSheet(kind: kind, travellerName: travellerName, range: range));

  static const double maxWidth = 560;

  @override
  State<DriverWithdrawSheet> createState() => _DriverWithdrawSheetState();
}

class _DriverWithdrawSheetState extends State<DriverWithdrawSheet> {
  static const double _pillFont = 14;

  ReasonChip? _picked;

  bool get _booking => widget.kind == DriverWithdrawKind.booking;

  @override
  Widget build(BuildContext context) {
    final reasons = _booking ? DriverWithdrawSheet.bookingReasons : DriverWithdrawSheet.requestReasons;
    final picked = _picked;
    final small = Ink3D.text(12, FontWeight.w400, TripLook.mutedText, height: 1.5, letterSpacing: 0);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(top: DS.gv(18), right: DS.s(48)),
          child: Text(
            _booking ? TaxiWorkStrings.withdrawBookingTitle : TaxiWorkStrings.withdrawRequestTitle,
            style: Ink3D.text(18, FontWeight.w700, Ink3D.title, height: 1.3, letterSpacing: 0),
          ),
        ),
        Gap.v(2),
        Text(
          _booking ? TaxiWorkStrings.withdrawBookingSub(widget.travellerName, widget.range) : TaxiWorkStrings.withdrawRequestSub,
          style: small,
        ),
        Gap.v(16),
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      _booking ? TaxiWorkStrings.whyWithdrawing : TaxiWorkStrings.reason,
                      style: Ink3D.text(11.5, FontWeight.w700, Ink3D.title, letterSpacing: 0),
                    ),
                  ),
                  if (_booking) Text(' *', style: Ink3D.text(11.5, FontWeight.w700, DesignColors.error, letterSpacing: 0)),
                ],
              ),
            ),
            Text(_booking ? TaxiWorkStrings.required : TaxiWorkStrings.askedByTraveller, style: Ink3D.text(11, FontWeight.w400, TripLook.mutedText, letterSpacing: 0)),
          ],
        ),
        Gap.v(8),
        for (var i = 0; i < reasons.length; i++) ...[
          if (i > 0) Gap.v(8),
          _ReasonRow(
            key: ValueKey('driver_reason_${reasons[i].wire}'),
            label: DriverWithdrawSheet.labelOf(reasons[i]),
            selected: reasons[i] == picked,
            onTap: () => setState(() => _picked = reasons[i]),
          ),
        ],
        if (_booking) ...[
          Gap.v(12),
          Container(
            key: const ValueKey('driver_withdraw_note'),
            padding: DS.sym(h: 12, v: 10),
            decoration: BoxDecoration(color: TaxiStatusLook.warnFill, borderRadius: DS.circular(12)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Art3D(asset: ListingArt.calendar, size: 24, shadowAlpha: 0),
                Gap.h(10),
                Expanded(
                  child: Text(TaxiWorkStrings.reopensNote(widget.travellerName),
                      style: Ink3D.text(11.5, FontWeight.w600, TaxiStatusLook.warnText, height: 1.45, letterSpacing: 0)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GradientPillButton(
          key: const ValueKey('driver_withdraw_confirm'),
          tone: ListingTone.indigo,
          label: TaxiWorkStrings.confirmWithdraw,
          height: 46,
          fontSize: _pillFont,
          enabled: picked != null,
          onTap: picked == null ? null : () => Navigator.pop(context, picked),
        ),
        Gap.v(10),
        WhitePillButton(
          key: const ValueKey('driver_withdraw_keep'),
          tone: ListingTone.indigo,
          label: _booking ? TaxiWorkStrings.keepBooking : TaxiWorkStrings.keep,
          height: 46,
          fontSize: _pillFont,
          onTap: () => Navigator.pop(context),
        ),
      ],
    );
    final panel = AppSheetHold(
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(maxHeight: math.max(DS.s(200), AppSheet.closedRoom(context))),
        decoration: BoxDecoration(
          color: DesignColors.surface,
          borderRadius: DS.br(TaxiStatusLook.sheetRadius),
          boxShadow: DS.shadows(TaxiStatusLook.sheetShadow),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('driver_withdraw_scroll'),
                padding: DS.insets(l: 16, t: 24, r: 16),
                child: content,
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(DS.s(16), DS.gv(14), DS.s(16), DS.s(18) + MediaQuery.paddingOf(context).bottom),
              child: actions,
            ),
            const AppSheetSpacer(),
          ],
        ),
      ),
    );
    final sheet = Stack(
      children: [
        panel,
        Positioned(
          top: DS.s(10),
          left: 0,
          right: 0,
          child: Center(
            child: Container(width: DS.s(46), height: DS.s(5), decoration: BoxDecoration(color: DesignColors.border, borderRadius: DS.circular(3))),
          ),
        ),
        Positioned(right: DS.s(12), top: DS.s(12), child: const SheetCloseButton()),
      ],
    );
    return Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: DriverWithdrawSheet.maxWidth), child: sheet),
    );
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tap3D(
      onTap: onTap,
      label: label,
      selected: selected,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(48)),
        padding: DS.sym(h: 12, v: 10),
        decoration: BoxDecoration(
          color: selected ? DesignColors.brandTint : DesignColors.surface,
          borderRadius: DS.circular(16),
          border: Border.all(color: selected ? DesignColors.brandRoyal : DesignColors.divider, width: DS.s(1)),
        ),
        child: Row(
          children: [
            Container(
              width: DS.s(22),
              height: DS.s(22),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: selected ? ListingTone.indigo.gradient : null,
                border: selected ? null : Border.all(color: DesignColors.border, width: DS.s(1.5)),
              ),
              child: selected ? Icon(Icons.check_rounded, size: DS.s(15), color: DesignColors.textInverse) : null,
            ),
            Gap.h(12),
            Expanded(child: Text(label, style: Ink3D.text(12.5, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
          ],
        ),
      ),
    );
  }
}
