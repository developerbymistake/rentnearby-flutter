import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/error_messages.dart';
import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../owner_core/calendar/models/calendar_models.dart';
import '../../owner_core/data/owner_args.dart';
import '../../owner_core/data/owner_error_types.dart';
import '../../owner_core/data/owner_result.dart';
import '../../owner_core/json/owner_dates.dart';
import '../../owner_core/look/owner_look.dart';
import '../../owner_core/plan/gate_keys.dart';
import '../../owner_core/plan/plan_gate.dart';
import '../../owner_core/plan/plan_keys.dart';
import '../../owner_core/sheets/owner_confirm.dart';
import '../../owner_core/sheets/owner_states.dart';
import '../../owner_core/strings/owner_shared_strings.dart';
import '../calendar/models/stay_calendar_models.dart';
import '../calendar/stay_entry_rows.dart';
import '../calendar/widgets/stay_calendar_widgets.dart';
import '../home/stay_owner_home_controller.dart';
import '../hub/stay_hub_controller.dart';
import '../strings/stay_gate_strings.dart';
import '../strings/stay_gate_strings_calendar.dart';
import '../strings/stay_hub_strings.dart';
import '../strings/stay_special_price_strings.dart';
import '../widgets/stay_widgets.dart';
import 'stay_special_price_sheet.dart';
import 'stay_special_prices_controller.dart';

class StaySpecialPricesScreen extends StatefulWidget {
  const StaySpecialPricesScreen({super.key, this.args = const {}, this.controller});

  final Map<String, dynamic> args;
  final StaySpecialPricesController? controller;

  @override
  State<StaySpecialPricesScreen> createState() => _StaySpecialPricesScreenState();
}

class _StaySpecialPricesScreenState extends State<StaySpecialPricesScreen> {
  late final StaySpecialPricesController c;
  late final bool _owns;

  @override
  void initState() {
    super.initState();
    final given = widget.controller;
    _owns = given == null;
    c = given ?? Get.put(StaySpecialPricesController(), tag: StaySpecialPricesController.tag);
    c.fetch().then((_) => _prefill());
  }

  @override
  void dispose() {
    if (_owns && Get.isRegistered<StaySpecialPricesController>(tag: StaySpecialPricesController.tag)) {
      Get.delete<StaySpecialPricesController>(tag: StaySpecialPricesController.tag, force: true);
    }
    super.dispose();
  }

  Future<void> _prefill() async {
    if (!mounted || c.page == null) return;
    final from = OwnerDates.day(OwnerArgs.text(widget.args, 'dateFrom'));
    final to = OwnerDates.day(OwnerArgs.text(widget.args, 'dateTo')) ?? from;
    final festival = OwnerArgs.id(widget.args, 'festivalId');
    if (from == null && festival == null) return;
    if (_reviewBlocks()) return;
    if (from != null && to != null) {
      final exact = c.ruleFor(from, to);
      if (exact != null) {
        await StaySpecialPriceSheet.open(context, c, rule: exact);
        return;
      }
      if (festival != null && c.overlapping(from, to) != null) return;
    }
    if (!mounted) return;
    await StaySpecialPriceSheet.open(context, c, from: from, to: to, festivalId: festival);
  }

  Future<void> _add() async {
    if (_reviewBlocks()) return;
    await StaySpecialPriceSheet.open(context, c);
  }

  static const String _stayLocked = 'StayLocked';

  bool get _underReview => StayHubController.maybe?.stay?.isPendingReview ?? StayOwnerHomeController.maybe?.data?.listing.underReview ?? false;

  bool _reviewBlocks() {
    if (!_underReview) return false;
    AppToast.info(StayHubStrings.underReview);
    return true;
  }

  Future<void> _delete(SpecialPriceBand r) async {
    final ok = await OwnerConfirm.ask(
      context,
      title: StaySpecialPriceStrings.deleteTitle,
      confirm: StaySpecialPriceStrings.delete,
      cancel: StaySpecialPriceStrings.cancel,
      destructive: true,
      tone: ListingTone.indigo,
      art: ListingArt.diyaLamp,
    );
    if (!ok || !mounted) return;
    final res = await c.delete(r);
    if (res is OwnerRefused<void> && res.type == _stayLocked) {
      AppToast.info(res.message ?? StayHubStrings.underReview);
    } else if (res is OwnerRefused<void> && res.type == OwnerErrorTypes.specialPriceSavesLimit) {
      AppToast.info(StaySpecialPriceStrings.savesLimit);
    } else if (res is OwnerRefused<void> && PlanGate.handleInactive(res)) {
      return;
    } else if (res is! OwnerOk<void>) {
      ErrorMessages.show(res);
    }
  }

  Future<void> _toggle(SpecialPriceBand r) async {
    final res = await c.toggle(r);
    if (!mounted || res is OwnerOk) return;
    if (res is OwnerRefused && PlanGate.handleInactive(res)) return;
    if (res is OwnerRefused && res.type == _stayLocked) {
      AppToast.info(res.message ?? StayHubStrings.underReview);
    } else if (res is OwnerRefused && res.type == OwnerErrorTypes.specialPriceSavesLimit) {
      AppToast.info(StaySpecialPriceStrings.savesLimit);
    } else if (res is OwnerRefused && await PlanGate.handleRefusal(context, res, StayGateStringsCalendar.fromRefusal)) {
      return;
    } else {
      ErrorMessages.show(res, action: ErrorAction.specialPrice);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DesignColors.scaffold,
      body: StayPageGround(
        child: Column(
        children: [
          StayCalHeader(
            title: StaySpecialPriceStrings.title,
            subtitle: StaySpecialPriceStrings.sub(c.listingName),
            plus: c.plus,
          ),
          Expanded(
            child: Obx(() {
              final load = c.load.value;
              c.busyIds.length;
              return OwnerStateView<StaySpecialPricesPage>(
                load: load,
                look: OwnerLook.blue,
                words: const OwnerStateWords(),
                onRetry: c.fetch,
                data: (context, page, stale) => _list(page, stale),
              );
            }),
          ),
          Obx(() {
            c.load.value;
            final full = c.meter?.full ?? false;
            return StayCalBar(primary: StaySpecialPriceStrings.addButton, onPrimary: full && !PlanGate.canUpgrade ? null : _add);
          }),
        ],
        ),
      ),
    );
  }

  Widget _list(StaySpecialPricesPage page, bool stale) {
    final rules = page.items;
    final m = c.meter;
    return RefreshIndicator(
      onRefresh: c.fetch,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (stale) const SliverToBoxAdapter(child: OwnerStaleLine()),
          if (PlanGate.canUpgrade) SliverToBoxAdapter(child: _strip()),
          SliverToBoxAdapter(child: _tiles(page, m)),
          if (rules.isEmpty) const SliverToBoxAdapter(child: StayEmpty(art: ListingArt.diyaLamp, line: StaySpecialPriceStrings.none)),
          SliverList.builder(
            itemCount: rules.length,
            itemBuilder: (context, i) => _RuleCard(
              rule: rules[i],
              rooms: page.rooms,
              busy: c.busyIds.contains(rules[i].id),
              locked: _underReview,
              onToggle: () => _toggle(rules[i]),
              onEdit: () => StaySpecialPriceSheet.open(context, c, rule: rules[i]),
              onDelete: () => _delete(rules[i]),
              inactiveReason: rules[i].pausedByPlan ? StayGateStrings.specialInactive(PlanGate.limit(PlanKey.specialPrices)) : null,
            ),
          ),
          const SliverToBoxAdapter(child: StayNote(text: StaySpecialPriceStrings.shieldNote)),
          SliverToBoxAdapter(child: Gap.v(24)),
        ],
      ),
    );
  }

  Widget _strip() {
    final free = PlanGate.limit(PlanKey.specialPrices);
    final plus = PlanKeys.plusSeed[PlanKey.specialPrices] ?? free;
    void open() => PlanGate.showLimit(context, StayGateStringsCalendar.g12(endsOn: c.soonestEnd));
    return PlainCard(
      margin: DS.insets(l: 18, t: 8, r: 18),
      child: InkWell(
        key: GateKeys.planStrip,
        onTap: open,
        child: Row(
          children: [
            ExcludeSemantics(child: Art3D(asset: ListingArt.crown, size: 28)),
            Gap.h(10),
            Expanded(child: Text(StayGateStrings.specialStrip(free, plus), style: Ink3D.text(11.5, FontWeight.w600, Ink3D.sub, height: 1.4, letterSpacing: 0))),
            Gap.h(8),
            KeyedSubtree(key: GateKeys.seePlus, child: StayPill(label: OwnerSharedStrings.seePlus, kind: StayPillKind.indigo, onTap: open)),
          ],
        ),
      ),
    );
  }

  Widget _tiles(StaySpecialPricesPage page, Meter? m) {
    final rooms = page.rooms.take(2).toList();
    final used = m?.used ?? page.items.length;
    final limit = m?.limit ?? 0;
    return StayStatCard(
      margin: DS.insets(l: 18, t: 12, r: 18),
      stats: [
        if (PlanGate.paymentOn && limit > 0)
          (StaySpecialPriceStrings.meterCount(used, limit), StaySpecialPriceStrings.meterLabel(c.plus, limit))
        else
          ('$used', StaySpecialPriceStrings.meterLabelOff),
        if (rooms.isNotEmpty)
          (
            StaySpecialPriceStrings.basePrices([for (final r in rooms) r.basePrice]),
            StaySpecialPriceStrings.basePricesLabel([for (final r in rooms) r.shortName]),
          ),
      ],
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({required this.rule, required this.rooms, required this.busy, required this.onToggle, required this.onEdit, required this.onDelete, this.locked = false, this.inactiveReason});

  final bool locked;
  final String? inactiveReason;

  final SpecialPriceBand rule;
  final List<StayPriceRoom> rooms;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final r = rule;
    final name = r.label ?? StaySpecialPriceStrings.yourDates;
    final f = r.dateFrom ?? DateTime(2000);
    final t = r.dateTo ?? f;
    final known = r.direction != PriceDirection.unknown;
    final lower = r.direction == PriceDirection.lower;
    final range = StaySpecialPriceStrings.rangeTo(f, t);
    final priceLine = StayEntryRows.priceLine(r, rooms);
    final live = !r.isPaused && !r.pausedByPlan;
    final dim = r.isPaused || r.pausedByPlan;
    return Opacity(
      opacity: dim ? Alpha.v72 : Alpha.full,
      child: PlainCard(
        margin: DS.insets(l: 18, t: 12, r: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              ExcludeSemantics(child: Art3D(asset: StayCalArt.rule(r.label), size: 34)),
              Gap.h(10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                  Text(known ? StaySpecialPriceStrings.ruleLine(range, r.percent, lower) : range, style: Ink3D.text(10.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
                ]),
              ),
              if (known) ...[
                Gap.h(8),
                StayTag(label: lower ? StaySpecialPriceStrings.lower : StaySpecialPriceStrings.higher, color: lower ? StayCalInk.paid : StayCalInk.due),
              ],
            ]),
            if (priceLine.isNotEmpty) ...[
              Gap.v(10),
              Container(
                padding: DS.sym(h: 12, v: 10),
                decoration: BoxDecoration(color: DesignColors.brandTint, borderRadius: DS.circular(16)),
                child: Text(priceLine, style: Ink3D.text(10.5, FontWeight.w700, DesignColors.brandNavy, height: 1.5, letterSpacing: 0)),
              ),
            ],
            Gap.v(8),
            if (inactiveReason != null && !locked)
              Padding(
                padding: EdgeInsets.only(bottom: DS.gv(6)),
                child: Text(inactiveReason!, style: Ink3D.text(11.5, FontWeight.w500, Ink3D.grey, height: 1.35, letterSpacing: 0)),
              ),
            if (locked)
              Text(StayHubStrings.underReview, style: Ink3D.text(11, FontWeight.w600, Ink3D.grey, letterSpacing: 0))
            else
              Row(children: [
                Expanded(
                  child: Semantics(
                    label: StaySpecialPriceStrings.a11ySwitch(name, live),
                    toggled: live,
                    child: Row(children: [
                      Switch3D(tone: ListingTone.indigo, value: live, onChanged: busy ? null : (_) => onToggle()),
                      Gap.h(8),
                      Flexible(
                        child: Text(
                          r.pausedByPlan ? StaySpecialPriceStrings.pausedOnFree : (live ? StaySpecialPriceStrings.live : StaySpecialPriceStrings.paused),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Ink3D.text(11.5, FontWeight.w700, Ink3D.title, letterSpacing: 0),
                        ),
                      ),
                    ]),
                  ),
                ),
                Gap.h(6),
                if (!r.pausedByPlan) ...[
                  Semantics(
                    label: StaySpecialPriceStrings.a11yEdit(name),
                    button: true,
                    excludeSemantics: true,
                    child: StayPill(label: StaySpecialPriceStrings.edit, kind: StayPillKind.outline, onTap: onEdit),
                  ),
                  Gap.h(6),
                ],
                Semantics(
                  label: StaySpecialPriceStrings.a11yDelete(name),
                  button: true,
                  excludeSemantics: true,
                  child: StayPill(label: StaySpecialPriceStrings.delete, kind: StayPillKind.danger, busy: busy, onTap: onDelete),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}
