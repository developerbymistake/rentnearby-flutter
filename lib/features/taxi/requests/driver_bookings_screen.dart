import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/taxi_status_look.dart';
import 'package:bakhli/design/extra/trip_plan_look.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_insets.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/contact_launcher.dart';
import '../../owner_core/calendar/calendar_look.dart';
import '../../owner_core/ui/owner_ui.dart';
import '../../taxi_driver/widgets/taxi_page.dart';
import '../../trip/utils/taxi_result.dart';
import 'controllers/driver_bookings_controller.dart';
import 'models/driver_request_models.dart';
import 'strings/driver_bookings_strings.dart';
import 'widgets/driver_withdraw_sheet.dart';

class DriverBookingsScreen extends StatefulWidget {
  const DriverBookingsScreen({super.key, this.controller, this.onCall});

  final DriverBookingsController? controller;
  final void Function(String phone)? onCall;

  @override
  State<DriverBookingsScreen> createState() => _DriverBookingsScreenState();
}

class _DriverBookingsScreenState extends State<DriverBookingsScreen> {
  late final DriverBookingsController _c = widget.controller ?? DriverBookingsController.to;

  @override
  void initState() {
    super.initState();
    _c.reload();
  }

  void _call(String phone) => (widget.onCall ?? ContactLauncher.call)(phone);

  void _report<T>(TaxiResult<T> r, String okMessage) {
    switch (r) {
      case TaxiOk<T>():
        AppToast.success(okMessage);
      case TaxiStateInvalid<T>():
        AppToast.info(DriverBookingsStrings.alreadyChanged);
      case TaxiOffline<T>():
        AppToast.error(DriverBookingsStrings.offline);
      default:
        AppToast.error(DriverBookingsStrings.failed);
    }
  }

  Future<void> _withdraw(DriverBooking b) async {
    final chip = await DriverWithdrawSheet.show(context);
    if (chip == null) return;
    final r = await _c.withdraw(b, chip);
    if (mounted) _report(r, DriverBookingsStrings.withdrawn);
  }

  void _changeMonth(DateTime m) {
    _c.bookings.value = null;
    _c.loadMonth(m);
  }

  Future<void> _end(DriverBooking b) async {
    final r = await _c.endBooking(b);
    if (mounted) _report(r, DriverBookingsStrings.ended);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: OwnerUi.headerFill,
      body: Obx(() => OwnerPlainFrame(
            title: DriverBookingsStrings.title,
            subtitle: DriverBookingsStrings.monthName(_c.month.value),
            onBack: () => Get.back(),
            showIcons: false,
            child: Obx(_body),
          )),
    );
  }

  Widget _body() {
    final data = _c.bookings.value;
    final month = _c.month.value;
    final loading = _c.isBusy(DriverBookingAction.load);
    final failed = !loading && _c.hasFailed(DriverBookingAction.load);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.gv(22), DS.s(18), AppInsets.bottomViewPadding(context) + DS.s(24)),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SectionTitle(DriverBookingsStrings.calendar),
              _MonthCalendar(
                month: month,
                occupied: failed ? const [] : data?.occupied ?? const [],
                busy: loading,
                onMonth: _changeMonth,
              ),
              Gap.v(22),
              const _SectionTitle(DriverBookingsStrings.bookings),
              if (failed)
                TaxiStateCircle(
                  key: const ValueKey('driver_bookings_error'),
                  art: ListingArt.warning,
                  title: DriverBookingsStrings.loadFailedTitle,
                  body: DriverBookingsStrings.loadFailedMessage,
                  action: DriverBookingsStrings.retry,
                  onAction: _c.reload,
                )
              else if (data == null)
                for (var i = 0; i < 2; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: DS.gv(14)),
                    child: SkeletonBox(height: DS.s(96), radius: DS.radius(20)),
                  )
              else if (data.items.isEmpty)
                const TaxiStateCircle(
                  art: ListingArt.taxi,
                  title: DriverBookingsStrings.emptyTitle,
                  body: DriverBookingsStrings.emptyMessage,
                )
              else
                for (final b in data.items)
                  Padding(
                    padding: EdgeInsets.only(top: DS.gv(16)),
                    child: _BookingCard(
                      booking: b,
                      withdrawBusy: _c.isBusy(DriverBookingAction.withdraw, b.bookingId),
                      endBusy: _c.isBusy(DriverBookingAction.end, b.bookingId),
                      onWithdraw: () => _withdraw(b),
                      onEnd: () => _end(b),
                      onCall: _call,
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: Ink3D.text(19, FontWeight.w600, Ink3D.body, letterSpacing: 0));
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({required this.month, required this.occupied, required this.busy, required this.onMonth});

  final DateTime month;
  final List<DriverOccupiedRange> occupied;
  final bool busy;
  final void Function(DateTime month) onMonth;

  bool _taken(DateTime d) {
    for (final r in occupied) {
      final from = r.fromDay;
      final to = r.toDay;
      if (from == null || to == null) continue;
      final f = DateTime(from.year, from.month, from.day);
      final t = DateTime(to.year, to.month, to.day);
      if (!d.isBefore(f) && !d.isAfter(t)) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final lead = DateTime(month.year, month.month).weekday - 1;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((lead + days) / 7).ceil();
    return Container(
      margin: EdgeInsets.only(top: DS.gv(12)),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(28), boxShadow: OwnerUi.shadow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CalendarMonthHeader(
            title: DriverBookingsStrings.monthYear(month),
            backLabel: DriverBookingsStrings.previousMonth,
            nextLabel: DriverBookingsStrings.nextMonth,
            onBack: busy ? null : () => onMonth(DateTime(month.year, month.month - 1)),
            onNext: busy ? null : () => onMonth(DateTime(month.year, month.month + 1)),
          ),
          Padding(
            padding: DS.insets(l: 8, t: 12, r: 8, b: 8),
            child: Column(
              children: [
                const CalendarWeekdays(weekdays: DriverBookingsStrings.weekdays),
                for (var r = 0; r < rows; r++)
                  Padding(
                    padding: EdgeInsets.only(top: DS.gv(6)),
                    child: Row(
                      children: [
                        for (var k = 0; k < 7; k++)
                          Expanded(
                            child: () {
                              final n = r * 7 + k - lead + 1;
                              if (n < 1 || n > days) return SizedBox(height: DS.s(CalendarDayCell.height));
                              final taken = _taken(DateTime(month.year, month.month, n));
                              return _DayCell(
                                day: n,
                                taken: taken,
                                joinLeft: taken && k > 0 && n > 1 && _taken(DateTime(month.year, month.month, n - 1)),
                                joinRight: taken && k < 6 && n < days && _taken(DateTime(month.year, month.month, n + 1)),
                              );
                            }(),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.taken, required this.joinLeft, required this.joinRight});

  final int day;
  final bool taken;
  final bool joinLeft;
  final bool joinRight;

  @override
  Widget build(BuildContext context) => Semantics(
        label: taken ? '$day, ${DriverBookingsStrings.occupiedDay}' : '$day',
        excludeSemantics: true,
        child: KeyedSubtree(
          key: ValueKey(taken ? 'cal_taken_$day' : 'cal_free_$day'),
          child: CalendarDayCell(day: day, fill: taken ? CalFill.stayApp : CalFill.none, joinLeft: joinLeft, joinRight: joinRight),
        ),
      );
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.booking,
    required this.withdrawBusy,
    required this.endBusy,
    required this.onWithdraw,
    required this.onEnd,
    required this.onCall,
  });

  final DriverBooking booking;
  final bool withdrawBusy;
  final bool endBusy;
  final VoidCallback onWithdraw;
  final VoidCallback onEnd;
  final void Function(String phone) onCall;

  String get _chip => switch (booking.state) {
        BookingState.completed => DriverBookingsStrings.stateCompleted,
        BookingState.cancelled => DriverBookingsStrings.stateCancelled,
        _ => DriverBookingsStrings.stateOccupied,
      };

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final live = b.state == BookingState.booked || b.state == BookingState.inProgress;
    final phone = b.travellerPhone;
    final canWithdraw = b.state == BookingState.booked && b.canWithdraw;
    final canEnd = b.state == BookingState.inProgress && b.canEnd;
    final canCall = live && phone != null && phone.isNotEmpty;
    final busy = withdrawBusy || endBusy;
    return Container(
      padding: DS.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: OwnerUi.radius,
        border: live ? Border.all(color: TaxiStatusLook.goodLine, width: DS.s(2)) : null,
        boxShadow: OwnerUi.shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Art3D(asset: ListingArt.taxi, size: 44, shadowAlpha: 0),
              Gap.h(14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DriverBookingsStrings.range(b.fromDay, b.toDay),
                      style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0),
                    ),
                    Text(
                      DriverBookingsStrings.detail(
                        b.pickupName,
                        b.state == BookingState.completed ? DriverBookingsStrings.stateCompleted : b.travellerName,
                      ),
                      style: Ink3D.text(12.5, FontWeight.w400, TripLook.mutedText, letterSpacing: 0),
                    ),
                    Gap.v(4),
                    TaxiDotTag(
                      key: ValueKey('booking_chip_${b.bookingId}'),
                      label: _chip,
                      color: b.state == BookingState.cancelled ? TaxiTagInk.grey : TaxiTagInk.green,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (canWithdraw || canEnd || canCall)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(12)),
              child: Row(
                children: [
                  if (canWithdraw)
                    Expanded(
                      child: SecondaryButton(
                        key: ValueKey('booking_withdraw_${b.bookingId}'),
                        label: DriverBookingsStrings.withdraw,
                        height: 44,
                        compact: true,
                        onPressed: busy ? null : onWithdraw,
                      ),
                    ),
                  if (canWithdraw && (canEnd || canCall)) Gap.h(10),
                  if (canEnd)
                    Expanded(
                      child: PrimaryButton(
                        key: ValueKey('booking_end_${b.bookingId}'),
                        label: DriverBookingsStrings.endTrip,
                        height: 44,
                        compact: true,
                        onPressed: busy ? null : onEnd,
                      ),
                    ),
                  if (canEnd && canCall) Gap.h(10),
                  if (canCall)
                    Expanded(
                      child: SecondaryButton(
                        key: ValueKey('booking_call_${b.bookingId}'),
                        label: DriverBookingsStrings.call,
                        height: 44,
                        compact: true,
                        icon: Icon(Icons.call_rounded, size: DS.s(16), color: KitTone.brand.accentDark),
                        onPressed: () => onCall(phone),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
