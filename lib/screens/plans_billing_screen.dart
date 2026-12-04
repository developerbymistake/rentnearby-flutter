import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_plans.dart';
import '../config/app_insets.dart';
import '../config/app_routes.dart';
import '../controllers/auth_controller.dart';
import '../controllers/plan_controller.dart';
import '../features/owner_core/data/owner_cache.dart';
import '../features/owner_core/home/owner_home_models.dart';
import '../features/owner_core/plan/plan_card_state.dart';
import '../features/plan_limits/item_limit_strings.dart';
import '../features/plan_limits/locked_items_sheet.dart';
import '../features/plan_limits/plan_limit_look.dart';
import '../features/plan_limits/plan_limit_widgets.dart';
import '../features/plan_limits/seeker_billing_parts.dart';
import '../features/plan_limits/seeker_plan_copy.dart';
import '../features/plan_limits/seeker_plan_keys.dart';
import '../features/plan_limits/usage_meters.dart';
import '../features/social/shared/social_me_controller.dart';
import '../models/browse_item.dart';
import '../models/my_plan_model.dart';
import '../models/plan_model.dart';
import '../models/plan_purchase_result.dart';
import '../models/store_product.dart';
import '../utils/app_toast.dart';
import '../utils/input_formatters.dart';
import '../widgets/plan_compare_table.dart';
import '../widgets/plan_subscription_card.dart';
import '../widgets/plan_words.dart';
import '../widgets/purchase_status_sheet.dart';
import 'profile_screen.dart';

class PlansBillingScreen extends StatefulWidget {
  const PlansBillingScreen({super.key});
  @override
  State<PlansBillingScreen> createState() => _PlansBillingScreenState();
}

class _PlansBillingScreenState extends State<PlansBillingScreen> {
  final _plans = Get.find<PlanController>();
  final _couponCtrl = TextEditingController();
  final _selectedPlanId = Rxn<String>();
  final _quote = Rxn<PlanQuote>();
  final _quoteLoading = false.obs;
  final _quoteError = Rxn<String>();
  final _appliedCoupon = Rxn<String>();
  final _showCoupon = false.obs;
  int _quoteSeq = 0;
  bool _sheetOpen = false;
  OwnerWeekly? _weekly;

  // One billing cycle for every role (arch/04 S1); the wire field stays and is always 1.
  static const int _cycle = 1;
  Worker? _purchaseWorker;
  Worker? _catalogWorker;

  @override
  void initState() {
    super.initState();
    _weekly = _readWeekly();
    _load().then((_) => _autoSelect());
    _catalogWorker = ever<PlanCatalogModel?>(_plans.catalog, (_) => _autoSelect());
    _purchaseWorker = ever<PurchaseStatus?>(_plans.activePurchase, (v) {
      if (v == null) {
        if (_sheetOpen && mounted) Navigator.of(context).pop();
        return;
      }
      _maybeShowStatusSheet();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowStatusSheet());
  }

  @override
  void dispose() {
    _purchaseWorker?.dispose();
    _catalogWorker?.dispose();
    _couponCtrl.dispose();
    super.dispose();
  }

  static OwnerWeekly? _readWeekly() {
    if (!Get.isRegistered<AuthController>()) return null;
    final raw = OwnerCache.read(Get.find<AuthController>().user.value?.id, OwnerCacheKeys.home);
    if (raw == null) return null;
    return OwnerHomeDto.fromJson(raw).planCard?.weekly;
  }

  Future<void> _load({bool force = false}) => Future.wait([
        _plans.refreshPlan(force: force),
        _plans.loadCatalog(force: force),
        _plans.loadHistory(),
      ]);

  void _autoSelect() {
    if (!mounted || _selectedPlanId.value != null) return;
    final me = _plans.myPlan.value;
    final paid = _plans.plans.where((p) => !p.isDefault && p.prices.isNotEmpty).toList();
    if (!me.paymentEnabled || paid.isEmpty) return;
    final plan = paid.firstWhereOrNull((p) => p.playProductId != null && p.playProductId == me.play?.productId) ??
        paid.first;
    _selectPlan(plan);
  }

  Color get _accent => PlanAccent.of(_plans.myPlan.value.featureKey);

  void _maybeShowStatusSheet() {
    if (!mounted || _sheetOpen || _plans.activePurchase.value == null) return;
    _sheetOpen = true;
    showDockSheet<void>(
      context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.none,
      barrierColor: PlanInk.scrim,
      builder: (_) => PurchaseStatusSheet(accent: _accent, tone: PlanLook.toneOf(_plans.myPlan.value.featureKey)),
    ).whenComplete(() {
      _sheetOpen = false;
      final wasOpen = (_plans.activePurchase.value?.isOpen ?? false) && !_plans.pollTimedOut.value;
      _plans.dismissPurchase();
      _plans.loadHistory();
      if (wasOpen) _plans.refreshPlan(force: true);
      if (_selectedPlanId.value != null) _requestQuote();
    });
  }

  Future<void> _requestQuote() async {
    final planId = _selectedPlanId.value;
    if (planId == null) return;
    final seq = ++_quoteSeq;
    final plan = _plans.plans.firstWhereOrNull((p) => p.id == planId);
    if (plan != null && _isOwned(plan)) {
      _quote.value = null;
      _quoteError.value = null;
      _quoteLoading.value = false;
      return;
    }
    _quoteLoading.value = true;
    _quoteError.value = null;
    final result = await _plans.quote(planId, _cycle, _appliedCoupon.value);
    if (seq != _quoteSeq) return;
    _quoteLoading.value = false;
    switch (result) {
      case QuoteSuccess():
        _quote.value = result.quote;
      case QuoteFailure():
        _quote.value = null;
        if (result.errorType == 'CouponInvalid') {
          _appliedCoupon.value = null;
          _couponCtrl.clear();
          AppToast.error(_isSeeker ? ItemLimitStrings.couponInvalid : (_plans.isPlay ? 'Coupon not valid with Google Play' : result.message));
          _requestQuote();
          return;
        }
        _quoteError.value = result.message;
    }
  }

  void _selectPlan(PlanModel plan) {
    if (_selectedPlanId.value == plan.id) return;
    _selectedPlanId.value = plan.id;
    _quote.value = null;
    _requestQuote();
  }

  void _applyCoupon() {
    final code = _couponCtrl.text.trim();
    if (code.isEmpty) return;
    FocusScope.of(context).unfocus();
    _appliedCoupon.value = code.toUpperCase();
    _requestQuote();
  }

  void _clearCoupon() {
    _appliedCoupon.value = null;
    _couponCtrl.clear();
    _showCoupon.value = false;
    _requestQuote();
  }

  Future<void> _buy(PlanModel plan) => _plans.purchase(plan, _cycle, _appliedCoupon.value);

  Future<void> _startTrial(PlanModel plan) async {
    if (_plans.isPlay) {
      await _plans.purchase(plan, _cycle, null, useTrial: true);
    } else {
      await _plans.startTrial(plan.id);
    }
  }

  bool _isOwned(PlanModel plan) {
    final p = _plans.myPlan.value.play;
    final price = plan.priceFor(_cycle);
    return p != null &&
        p.ownsActivePlan &&
        plan.playProductId != null &&
        p.productId == plan.playProductId &&
        price?.playBasePlanId != null &&
        p.basePlanId == price!.playBasePlanId;
  }

  bool get _isSeeker => _plans.myPlan.value.featureKey == SeekerPlanKeys.featureKey;

  String? _monthlyPrice(PlanModel plan) {
    if (_plans.isPlay) return _plans.storePriceFor(plan, _cycle)?.formatted;
    final price = plan.priceFor(_cycle);
    return price == null ? null : BrowseItem.inr(price.priceInr);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final key = _lookKey();
      final tone = PlanLook.toneOf(key);
      return KitStatusBar(
        lightIcons: false,
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: PlanLook.pageOf(key),
          body: SafeArea(
            bottom: false,
            child: Column(children: [
              // Keyboard page rule: the header stays fixed, only the list viewport shrinks and the bar rides the keyboard.
              _header(tone, _plans.myPlan.value.featureKey),
              Expanded(
                child: KeyboardShield(
                  child: RefreshIndicator(
                    color: tone.g2,
                    onRefresh: () => _load(force: true).then((_) => _autoSelect()),
                    child: _list(tone),
                  ),
                ),
              ),
              KeyboardDock(safeArea: false, child: _stickyBar()),
            ]),
          ),
        ),
      );
    });
  }

  String? _lookKey() {
    final key = _plans.myPlan.value.featureKey;
    if (key != null || !Get.isRegistered<AuthController>()) return key;
    final auth = Get.find<AuthController>();
    if (auth.canListStays.value) return 'Stay';
    if (auth.canListTaxis.value) return 'Taxi';
    return null;
  }

  Widget _header(ListingTone tone, String? key) {
    final subtitle = key == null ? null : PlanCopies.of(key)?.subtitle;
    final look = _lookKey();
    if (look == 'Stay' || look == 'Taxi') {
      return PageHeader3D(
        key: const ValueKey('plans_header'),
        tone: tone,
        title: PlanWords.title,
        subtitle: subtitle,
        art: ListingArt.moneyBag,
        artSize: MediaQuery.sizeOf(context).width < 380 ? 108 : 128,
        onBack: () => Get.back(),
        bottom: key == null ? null : _historyButton(tone),
      );
    }
    return Column(
      key: const ValueKey('plans_header'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlainHeader(safeTop: false, tone: tone, title: PlanWords.title, subtitle: subtitle, onBack: () => Get.back()),
        if (key != null) _historyButton(tone),
      ],
    );
  }

  Widget _list(ListingTone tone) {
    final me = _plans.myPlan.value;
    final loading = _plans.isLoadingPlan.value;
    final catalogLoading = _plans.isLoadingCatalog.value;
    final paidPlans = _plans.plans.where((p) => !p.isDefault && p.prices.isNotEmpty).toList();
    final accent = PlanAccent.of(me.featureKey);
    final state = PlanCardStates.ofPlan(me);
    final copy = PlanCopies.of(me.featureKey);
    final values = PlanValues.fromCatalog(_plans.plans);
    final barVisible = _barVisible(me, paidPlans, state) || _seekerFootLabel(me, state) != null;
    final weekly = _weekly;
    final week = copy != null && copy.showsWeek && state == PlanCardState.plus && weekly != null ? copy.weekCells(weekly) : const <(String, String)>[];
    final List<Widget> children;
    var settled = true;
    if (me.featureKey == null && !loading && _plans.planLoadFailed.value) {
      children = [_loadFailedState(tone)];
    } else if (me.featureKey == null) {
      settled = !loading;
      children = loading ? _loadingBlocks() : [_emptyState(tone)];
    } else if (_isSeeker) {
      children = _seekerChildren(me, state, paidPlans, values, catalogLoading, tone);
    } else {
      children = [
        _currentPlanCard(me, tone, state, copy, values),
        if (me.play != null)
          PlanSubscriptionCard(
            me: me,
            accent: accent,
            state: state,
            note: state == PlanCardState.grace ? PlanWords.plusKeepsWorking : copy?.subNote(state, me, values),
            onHoldBody: copy?.onHoldBody,
            chooseLabel: copy?.chooseLabelFor(me),
            onChoose: copy == null || !copy.canChoose(me) ? null : () => copy.openChooseFor(me),
            onSubscribeAgain: () => _subscribeAgain(paidPlans),
          ),
        if (week.isNotEmpty)
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PlanSectionTitle(title: PlanWords.thisWeek, subtitle: PlanWords.whatPlusDid),
            PlanWeekCard3D(tone: tone, cells: week),
          ]),
        if (me.play == null && copy != null && copy.canChoose(me) && copy.chooseLabelFor(me) != null)
          PlanLinkChips(chips: [(copy.chooseLabelFor(me)!, () => copy.openChooseFor(me))]),
        if (state == PlanCardState.adminGrant && !me.paymentEnabled)
          const SizedBox.shrink()
        else if (!me.paymentEnabled)
          _comingSoon(copy, tone)
        else if (PlanCardStates.showsBuy(state) || PlanCardStates.showsCompare(state)) ...[
          if (paidPlans.isEmpty)
            _plansPlaceholder(catalogLoading, tone)
          else
            ..._purchaseSection(me, paidPlans, accent, tone, state, copy, values),
          if (paidPlans.isEmpty && _plans.isPlay && PlanCardStates.showsCompare(state)) PlanLinkChips(chips: [_restoreChip()]),
        ],
      ];
    }
    if (_isSeeker) {
      children.add(const PlanLegalLinks(onPrivacy: ProfileActions.openPrivacy, onTerms: ProfileActions.openTerms));
    }
    var i = 0;
    return StaggerHost(
      key: ValueKey(settled),
      count: 8,
      child: ListView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.only(bottom: DS.s(KitMetrics.sectionGap) + (barVisible ? 0 : AppInsets.bottomViewPadding(context))),
        children: [
          for (final w in children)
            if (!settled) w else StaggerItem(index: math.min(i++, 7), child: w),
        ],
      ),
    );
  }

  List<Widget> _loadingBlocks() => const [PlanSkeleton3D()];

  // Seeker frames S1-S5b: one 1-month Plus, the dark hero or the current-plan card, usage, perks, notes, coupon and restore.
  List<Widget> _seekerChildren(MyPlanModel me, PlanCardState state, List<PlanModel> paidPlans, PlanValues values, bool catalogLoading, ListingTone tone) {
    final copy = PlanCopies.of(me.featureKey) ?? const SeekerPlanCopy();
    final plus = paidPlans.isEmpty ? null : paidPlans.first;
    final price = plus == null ? null : _monthlyPrice(plus);
    final limits = SocialMeController.maybe?.itemLimits;
    final buy = me.paymentEnabled && PlanCardStates.showsBuy(state) && !PlanCardStates.plusValues(state) && state != PlanCardState.onHold;
    final coupon = buy && plus != null && _couponAllowed(plus) && _couponOpen;
    if (!me.paymentEnabled && state != PlanCardState.adminGrant) {
      return [_comingSoon(copy, tone)];
    }
    final rows = copy.compareRows(values);
    final endsAt = me.play?.expiryAt ?? me.endsAt;
    final resumes = me.play?.pausedAutoResumeAt;
    final locked = (state == PlanCardState.ended || state == PlanCardState.free) && limits != null && limits.lockedTotal > 0
        ? <Widget>[
            PlanNoteBox(text: ItemLimitStrings.lockedNote(limits.plans.locked, limits.events.locked), tone: PlanNoteTone.red, icon: NoteIcon.lock),
            Padding(
              padding: DS.insets(l: 20, t: 4, r: 20),
              child: Center(
                child: PlanTextAction(
                  key: const ValueKey('plans_manage_locked'),
                  label: '${ItemLimitStrings.manageLocked} ›',
                  onTap: () => LockedItemsSheet.show(context),
                ),
              ),
            ),
          ]
        : const <Widget>[];
    return [
      if (coupon) _couponRow(tone),
      if (state == PlanCardState.free || state == PlanCardState.unknown) ...[
        PlusHeroCard(price: price),
        if (paidPlans.isEmpty && catalogLoading)
          const PlanSkeleton3D(hero: false, rows: 2)
        else if (rows.isNotEmpty)
          Padding(
            padding: DS.insets(t: 14),
            child: PlanCompareTable(
              rows: const [],
              planRows: rows,
              paidNames: const [ItemLimitStrings.plus],
              accent: PlanAccent.of(me.featureKey),
              featureKey: me.featureKey,
              headLabel: ItemLimitStrings.whatYouGetHead,
              showBest: false,
            ),
          ),
        const UsageMeters(),
        ...locked,
        const PlusPerkCards(),
      ] else ...[
        PlanSubscriptionCard(me: me, accent: PlanAccent.of(me.featureKey), state: state, price: price),
        const UsageMeters(),
        if (PlanCardStates.plusValues(state) && state != PlanCardState.cancelled && state != PlanCardState.grace) PlusHaveList(lines: SeekerPlanCopy.haveLines(values)),
        if (state == PlanCardState.cancelled && endsAt != null && limits != null && !limits.isUnknown)
          PlanNoteBox(text: ItemLimitStrings.afterEnd(ItemLimitStrings.date(endsAt), limits.plans.freeLimit, limits.events.freeLimit), tone: PlanNoteTone.amber),
        if (state == PlanCardState.grace) const PlanNoteBox(text: ItemLimitStrings.graceNote, tone: PlanNoteTone.red),
        if (state == PlanCardState.onHold)
          PlanNoteBox(
            text: me.play?.paused == true ? ItemLimitStrings.pausedNote(resumes == null ? null : ItemLimitStrings.date(resumes)) : ItemLimitStrings.onHoldNote,
            tone: PlanNoteTone.amber,
          ),
        ...locked,
      ],
      if (buy && _plans.isPlay)
        PlusLinksAndFinePrint(
          onCoupon: plus != null && _couponAllowed(plus) && !_couponOpen ? () => _showCoupon.value = true : null,
          restoreLabel: _restoreChip().$1,
          onRestore: _restoreChip().$2,
          showFinePrint: state == PlanCardState.free || state == PlanCardState.unknown,
        ),
    ];
  }

  bool _couponAllowed(PlanModel plan) {
    final isPlay = _plans.isPlay;
    final price = plan.priceFor(_cycle) ?? (plan.prices.isEmpty ? null : plan.prices.first);
    if (price == null) return false;
    final notConfigured = isPlay && (plan.playProductId == null || price.playBasePlanId == null);
    final owned = isPlay && _isOwned(plan);
    return !notConfigured && !owned && _plans.myPlan.value.play?.ownsActivePlan != true;
  }

  List<Widget> _purchaseSection(MyPlanModel me, List<PlanModel> paidPlans, Color accent, ListingTone tone, PlanCardState state, PlanRoleCopy? copy, PlanValues values) {
    final isPlay = _plans.isPlay;
    final selectedId = _selectedPlanId.value;
    final selected = paidPlans.firstWhereOrNull((p) => p.id == selectedId);
    final otherAccounts = _plans.otherAccountProducts.toSet();
    final otherAccount =
        isPlay && selected?.playProductId != null && otherAccounts.contains(selected!.playProductId);
    final showCoupon = selected != null && _couponAllowed(selected);
    final rows = copy?.compareRows(values) ?? const <PlanRowData>[];
    return [
      if (PlanCardStates.showsCompare(state) && rows.isNotEmpty)
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PlanSectionTitle(title: PlanWords.whatYouGet, subtitle: paidPlans.length == 1 ? PlanWords.freeVsPlus : 'Free vs ${paidPlans.map((p) => p.name).join(' vs ')}'),
          PlanCompareTable(
            rows: const [],
            planRows: rows,
            paidNames: [for (final p in paidPlans) p.name],
            accent: accent,
            featureKey: me.featureKey,
          ),
        ]),
      if (PlanCardStates.showsBuy(state))
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (paidPlans.length > 1) ...[
            const PlanSectionTitle(title: PlanWords.whatYouGet, subtitle: PlanWords.autoRenews),
            for (final plan in paidPlans) _planChipRow(plan, tone),
          ],
          if (otherAccount)
            Padding(
              padding: EdgeInsets.fromLTRB(DS.s(22), DS.gv(14), DS.s(22), 0),
              child: Text(PlanWords.subscribedOtherAccount,
                  style: TypeTokens.style(12.5, FontWeight.w500, color: TypeTokens.secondary)),
            ),
          if (showCoupon && _couponOpen) _couponRow(tone),
        ]),
      PlanLinkChips(chips: [
        if (showCoupon && !_couponOpen && PlanCardStates.showsBuy(state)) ('Have a coupon?', () => _showCoupon.value = true),
        if (isPlay && PlanCardStates.showsCompare(state)) _restoreChip(),
      ]),
    ];
  }

  Widget _planChipRow(PlanModel plan, ListingTone tone) => PlanChoiceChip3D(
        tone: tone,
        label: plan.name,
        selected: _selectedPlanId.value == plan.id,
        onTap: () => _selectPlan(plan),
      );

  bool get _couponOpen => _showCoupon.value || _appliedCoupon.value != null;

  Widget _comingSoon(PlanRoleCopy? copy, ListingTone tone) => PlanStateCard3D(
        tone: tone,
        art: ListingArt.star,
        title: PlanWords.paidPlansComing,
        message: copy?.offLine,
      );

  bool _barVisible(MyPlanModel me, List<PlanModel> paidPlans, PlanCardState state) {
    if (me.featureKey == null || !me.paymentEnabled || paidPlans.isEmpty || !PlanCardStates.showsBuy(state)) return false;
    if (_isSeeker && (PlanCardStates.plusValues(state) || state == PlanCardState.onHold)) return false;
    return true;
  }

  // The pinned button of a Seeker who cannot buy right now (S2, S3, S5, S5b): Google Play does the change.
  String? _seekerFootLabel(MyPlanModel me, PlanCardState state) {
    if (!_isSeeker || !me.paymentEnabled || me.play == null) return null;
    return switch (state) {
      PlanCardState.trial || PlanCardState.plus => PlanWords.manageInPlay,
      PlanCardState.cancelled => ItemLimitStrings.resubscribe,
      PlanCardState.grace => ItemLimitStrings.fixPayment,
      PlanCardState.onHold => me.play?.paused == true ? ItemLimitStrings.resumeInPlay : ItemLimitStrings.fixPayment,
      _ => null,
    };
  }

  Widget _seekerFoot(String label) => Container(
        key: const ValueKey('plans_seeker_foot'),
        padding: EdgeInsets.fromLTRB(DS.s(20), DS.s(12), DS.s(20), DS.s(22) + MediaQuery.paddingOf(context).bottom),
        child: GradientPillButton(
          key: const ValueKey('plans_seeker_cta'),
          tone: PlanLimitLook.action,
          label: label,
          height: 60,
          onTap: _plans.openManageSubscription,
        ),
      );

  Widget _stickyBar() {
    final me = _plans.myPlan.value;
    final paidPlans = _plans.plans.where((p) => !p.isDefault && p.prices.isNotEmpty).toList();
    final selectedId = _selectedPlanId.value;
    final appliedCoupon = _appliedCoupon.value;
    final state = PlanCardStates.ofPlan(me);
    final foot = _seekerFootLabel(me, state);
    if (foot != null) return _seekerFoot(foot);
    if (!_barVisible(me, paidPlans, state)) return const SizedBox.shrink();
    final seeker = _isSeeker;
    final plan = paidPlans.firstWhereOrNull((p) => p.id == selectedId) ?? paidPlans.first;
    final selected = selectedId == plan.id;
    final price = plan.priceFor(_cycle) ?? plan.prices.first;
    final quote = selected ? _quote.value : null;
    final quoteLoading = selected && _quoteLoading.value;
    final quoteError = selected ? _quoteError.value : null;
    final purchasing = _plans.isPurchasing.value;
    final isPlay = _plans.isPlay;
    final storeState = _plans.storeState.value;
    final storeCount = _plans.storeProducts.length;
    final storePrice = isPlay && storeCount >= 0 ? _plans.storePriceFor(plan, _cycle) : null;
    final notConfigured = isPlay && (plan.playProductId == null || price.playBasePlanId == null);
    final storeLoading = isPlay && !notConfigured && (storeState == StoreState.loading || storeState == StoreState.idle);
    final priceUnavailable = isPlay && !notConfigured && !storeLoading && storePrice == null;
    final owned = isPlay && _isOwned(plan);
    final holdBlocked = isPlay && PlanStateCopy.blocksPurchase(me);
    final trialOffer = isPlay ? _plans.trialOfferFor(plan) : null;
    // The server catalog is the switch: no trial days on the plan = no trial, even if Google still lists an offer.
    final trialDays = trialOffer != null && trialOffer.trialDays > 0 ? trialOffer.trialDays : plan.trialDays;
    final canTrial = state == PlanCardState.free &&
        me.trialAvailable &&
        plan.trialDays > 0 &&
        trialDays > 0 &&
        (isPlay ? trialOffer != null && !me.hasPaidPlan && !holdBlocked && !notConfigured : true);
    final ctaDisabled = purchasing || quoteLoading || notConfigured || storeLoading || priceUnavailable || holdBlocked || owned;

    final quoteSp = quote != null && quote.storePriceRequired ? _plans.storePriceFor(plan, quote.cycleMonths) : null;
    final monthly = _monthlyPrice(plan);
    final fallbackPrice = seeker
        ? (monthly == null ? null : ItemLimitStrings.perMonth(monthly))
        : (isPlay ? (storePrice != null ? '${storePrice.formatted} today' : null) : '${BrowseItem.inr(price.priceInr)} today');

    Widget right;
    if (owned || notConfigured || quoteError != null) {
      right = const SizedBox.shrink();
    } else if (storeLoading || (quoteLoading && quote == null)) {
      right = PlanBar3D.placeholder;
    } else if (priceUnavailable) {
      right = PlanBar3D.price(ItemLimitStrings.priceUnavailable, muted: true);
    } else if (quote != null && quote.isTrial) {
      right = PlanBar3D.price(PlanWords.freeFor(trialDays), good: true);
    } else if (quote != null && !quote.requiresPayment) {
      right = PlanBar3D.price('₹0 today');
    } else if (quote != null && quote.storePriceRequired) {
      right = quoteSp != null ? PlanBar3D.price(seeker ? ItemLimitStrings.perMonth(quoteSp.formatted) : '${quoteSp.formatted} today') : const SizedBox.shrink();
    } else if (quote != null && quote.discountInr + quote.creditInr > 0) {
      right = PlanBar3D.price('${BrowseItem.inr(quote.payableInr)} today');
    } else if (quote != null && !seeker) {
      right = PlanBar3D.price('${BrowseItem.inr(quote.payableInr)} today');
    } else {
      right = fallbackPrice != null ? PlanBar3D.price(fallbackPrice) : const SizedBox.shrink();
    }

    String? note;
    var noteKind = PlanNoteKind.plain;
    if (quoteError != null) {
      note = quoteError;
      noteKind = PlanNoteKind.bad;
    } else if (holdBlocked) {
      note = PlanWords.fixFirst;
      noteKind = PlanNoteKind.warn;
    } else if (quote != null && quote.storePriceRequired) {
      if (quote.isTrial && quoteSp != null) {
        note = 'Then ${quoteSp.formatted}/month.';
      } else if (quote.intent == 'Switch') {
        note = quote.playReplacementMode == 'deferred'
            ? 'Changes when your current period ends.'
            : 'Google adjusts the charge.';
      }
    } else if (quote != null) {
      final parts = [
        if (quote.discountInr > 0)
          '${quote.couponCode != null ? 'Coupon ${quote.couponCode}' : (appliedCoupon != null ? 'Coupon $appliedCoupon' : 'Discount')} − ₹${quote.discountInr}',
        if (quote.creditInr > 0) 'Unused plan credit − ₹${quote.creditInr}',
      ];
      if (parts.isNotEmpty) {
        note = parts.join(' · ');
        noteKind = PlanNoteKind.good;
      }
    }
    if (note == null && !seeker) note = PlanWords.renewsMonthly;

    final label = quoteLoading && quote == null && !owned && !notConfigured
        ? _buyLabel(plan, state)
        : _ctaLabel(plan, state, selected, quote, owned: owned, notConfigured: notConfigured, holdBlocked: holdBlocked);

    final tone = PlanLook.toneOf(me.featureKey);
    return PlanBar3D(
      tone: tone,
      left: seeker ? ItemLimitStrings.renewsMonthly : PlanWords.planMonthly(plan.name, monthly),
      right: right,
      note: note,
      noteKind: noteKind,
      ctaLabel: label,
      ctaLoading: purchasing && selected,
      onCta: ctaDisabled ? null : () => _onCta(plan, selected),
      trialLabel: canTrial ? (seeker ? ItemLimitStrings.startFreeTrial : PlanWords.tryFree(trialDays)) : null,
      onTrial: purchasing ? null : () => _startTrial(plan),
      trialNote: canTrial && monthly != null ? 'Then $monthly/month. Cancel anytime in Google Play.' : null,
    );
  }

  (String, VoidCallback?) _restoreChip() {
    final busy = _plans.isRestoring.value || _plans.isPurchasing.value;
    return (
      _plans.isRestoring.value ? 'Restoring...' : 'Restore purchases',
      busy ? null : () => _plans.restorePurchases(force: true, userInitiated: true),
    );
  }

  void _subscribeAgain(List<PlanModel> paidPlans) {
    final id = _plans.myPlan.value.play?.productId;
    final plan = paidPlans.firstWhereOrNull((p) => p.playProductId == id) ?? (paidPlans.isNotEmpty ? paidPlans.first : null);
    if (plan == null) return;
    if (_selectedPlanId.value == plan.id) {
      _onCta(plan, true);
    } else {
      _selectPlan(plan);
    }
  }

  Widget _historyButton(ListingTone tone) => PlanHistoryPill(
        tone: tone,
        art: TravelIcon.calendar,
        onTap: () => Get.toNamed(AppRoutes.planHistory),
      );

  Widget _emptyState(ListingTone tone) => PlanStateCard3D(
        tone: tone,
        art: ListingArt.luggage,
        title: 'No plans for you',
        message: 'Plans are for owners.',
      );

  Widget _loadFailedState(ListingTone tone) => PlanStateCard3D(
        tone: tone,
        art: ListingArt.worldMap,
        title: 'Could not load plan',
        message: 'Check your connection.',
        actionLabel: 'Retry',
        onAction: () => _load(force: true),
      );

  Widget _plansPlaceholder(bool loading, ListingTone tone) => loading
      ? const PlanSkeleton3D(hero: false, rows: 2)
      : PlanStateCard3D(tone: tone, art: ListingArt.star, title: 'No paid plans yet.');

  static String _date(DateTime d) => PlanStateCopy.date(d);

  Widget _currentPlanCard(MyPlanModel me, ListingTone tone, PlanCardState state, PlanRoleCopy? copy, PlanValues values) {
    final key = me.featureKey;
    final grantEnd = state == PlanCardState.adminGrant && me.endsAt != null
        ? 'Ends ${_date(me.endsAt!)}${me.daysLeft != null ? ' · ${me.daysLeft} days left' : ''}'
        : null;
    final subtitle = grantEnd ?? copy?.heroSubtitle(state, me) ?? (me.paymentEnabled ? PlanWords.noEndDate : PlanWords.freeForNow);
    final active = PlanCardStates.plusValues(state);
    return PlanHeroCard3D(
      tone: tone,
      art: PlanAccent.iconAsset(key),
      pills: [
        if (state == PlanCardState.trial) const PlanHeroPill(PlanWords.trial),
        active ? const PlanHeroPill(PlanWords.active, filled: true) : const PlanHeroPill(PlanWords.yourPlan, filled: true),
      ],
      name: active || (state == PlanCardState.onHold && me.hasPaidPlan) ? me.planName : PlanWords.free,
      subtitle: subtitle,
      items: copy?.heroLines(state, me, values) ?? const [],
      meter: copy?.heroMeter(state, me, values),
    );
  }

  void _onCta(PlanModel plan, bool selected) {
    if (!selected) {
      _selectPlan(plan);
      return;
    }
    if (_quote.value == null) {
      _requestQuote();
      return;
    }
    _buy(plan);
  }

  String _buyLabel(PlanModel plan, PlanCardState state) {
    if (_isSeeker) return state == PlanCardState.ended ? ItemLimitStrings.resubscribe : ItemLimitStrings.getPlus;
    return state == PlanCardState.ended ? PlanWords.subscribeAgain : 'Continue with ${plan.name}';
  }

  String _ctaLabel(PlanModel plan, PlanCardState state, bool selected, PlanQuote? quote,
      {required bool owned, required bool notConfigured, required bool holdBlocked}) {
    if (notConfigured) return 'Not available';
    if (owned) return PlanWords.currentPlan;
    if (holdBlocked) return _buyLabel(plan, state);
    if (!selected) return 'Select';
    if (quote == null) return 'Retry';
    if (!quote.requiresPayment) return 'Activate';
    return quote.intent == 'Switch' ? 'Switch' : _buyLabel(plan, state);
  }

  Widget _couponRow(ListingTone tone) {
    final applied = _appliedCoupon.value;
    return PlanCouponRow3D(
      key: const ValueKey('plans_coupon_row'),
      tone: tone,
      art: ListingArt.moneyBag,
      applied: applied != null,
      onTap: applied == null ? _applyCoupon : _clearCoupon,
      field: TextField(
        key: const ValueKey('plans_coupon_field'),
        controller: _couponCtrl,
        enabled: applied == null,
        textCapitalization: TextCapitalization.characters,
        inputFormatters: noEmojiInputFormatters,
        style: PlanCouponRow3D.fieldStyle(applied != null),
        decoration: InputDecoration(
          isCollapsed: true,
          filled: false,
          contentPadding: EdgeInsets.zero,
          hintText: _isSeeker ? 'Enter coupon code' : 'Coupon code',
          hintStyle: PlanCouponRow3D.hintStyle(),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
        ),
        onSubmitted: (_) => _applyCoupon(),
      ),
    );
  }
}
