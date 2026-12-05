import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/error_messages.dart';
import '../../../services/system_settings_channel.dart';
import '../../../services/taxi_ring_service.dart';
import '../../../widgets/ring/full_screen_ring_check.dart';
import '../../../widgets/ring/ring_strings.dart';
import '../../owner_core/ui/owner_ui.dart';
import '../../taxi_driver/calendar/taxi_calendar_widgets.dart' show TaxiBottomActions;
import '../../taxi_driver/widgets/taxi_page.dart';
import '../../trip/utils/taxi_result.dart';
import 'controllers/driver_ready_controller.dart';
import 'models/driver_request_models.dart';
import 'strings/driver_ready_strings.dart';

class DriverReadyScreen extends StatefulWidget {
  const DriverReadyScreen({super.key, this.controller, this.settings});

  final DriverReadyController? controller;
  final SystemSettingsChannel? settings;

  @override
  State<DriverReadyScreen> createState() => _DriverReadyScreenState();
}

class _DriverReadyScreenState extends State<DriverReadyScreen> with WidgetsBindingObserver, FullScreenRingCheck<DriverReadyScreen> {
  late final DriverReadyController _ctrl = widget.controller ?? DriverReadyController.to;
  late final SystemSettingsChannel _settings = widget.settings ?? SystemSettingsChannel.instance;
  static final ListingTone _tone = ListingTone.indigo;

  @override
  SystemSettingsChannel get fullScreenSettings => _settings;

  String? _testNote;
  bool _testOk = false;
  String _fallbackMaker = '';
  bool _askedMaker = false;
  late final Worker _makerWorker;

  @override
  void initState() {
    super.initState();
    _makerWorker = ever<DriverDeviceState?>(_ctrl.device, _askMaker);
    _askMaker(_ctrl.device.value);
    final args = Get.arguments;
    if (args is Map && args['test'] == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runTest();
      });
    }
  }

  @override
  void dispose() {
    _makerWorker.dispose();
    super.dispose();
  }

  void _askMaker(DriverDeviceState? d) {
    if (_askedMaker || d == null || d.manufacturer.trim().isNotEmpty) return;
    _askedMaker = true;
    _settings.deviceInfo().then((m) {
      if (mounted && m != null) setState(() => _fallbackMaker = m.manufacturer);
    });
  }

  Future<void> _runTest() async {
    setState(() => _testNote = null);
    final before = _ctrl.device.value;
    final r = await _ctrl.testRing();
    if (!mounted) return;
    final after = _ctrl.device.value;
    final shownNotSaved = r is! TaxiOk && !identical(before, after) && (after?.ringTested ?? false);
    setState(() {
      switch (r) {
        case TaxiOk(:final value):
          _testOk = value == DriverTestRing.shown;
          _testNote = _testOk ? DriverReadyStrings.testShown : DriverReadyStrings.testNotShown;
        default:
          _testOk = false;
          _testNote = shownNotSaved
              ? DriverReadyStrings.testNotSaved
              : (r is TaxiPaused ? DriverReadyStrings.testFailed : ErrorMessages.messageFor(r, fallback: DriverReadyStrings.testFailed));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return TaxiPlainPage(
      title: DriverReadyStrings.title,
      subtitle: DriverReadyStrings.subtitle,
      onBack: () => Get.back(),
      trailing: const ExcludeSemantics(child: Art3D(asset: TravelIcon.bell, size: 46, shadowAlpha: 0)),
      keepTrailing: true,
      child: Column(children: [
        Expanded(child: Obx(_body)),
        Obx(_bar),
      ]),
    );
  }

  Widget _bar() {
    final loaded = _ctrl.device.value != null;
    final missed = _ctrl.missedRings;
    final testDone = _ctrl.isDone(DriverReadyItem.testRing);
    final testing = _ctrl.isBusy(DriverReadyAction.testRing);
    if (!loaded) return const SizedBox.shrink();
    return TaxiBottomActions(vertical: true, children: [
      if (testing) Text(DriverReadyStrings.running, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w500, Ink3D.sub)),
      if (_testNote != null)
        Text(_testNote!, key: const ValueKey('ready_test_note'), textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w600, _testOk ? Ink3D.title : Ink3D.sub)),
      if (missed || !testDone)
        GradientPillButton(
          key: const ValueKey('ready_test_ring_primary'),
          tone: _tone,
          label: DriverReadyStrings.runTest,
          loading: testing,
          onTap: _runTest,
        )
      else
        WhitePillButton(
          key: const ValueKey('ready_test_ring'),
          tone: _tone,
          label: DriverReadyStrings.runTestAgain,
          enabled: !testing,
          onTap: _runTest,
        ),
    ]);
  }

  Widget _body() {
    final missed = _ctrl.missedRings;
    final loaded = _ctrl.device.value != null;
    final probeFailed = !loaded && _ctrl.hasFailed(DriverReadyAction.report) && !_ctrl.isBusy(DriverReadyAction.report);
    final ownMaker = _ctrl.device.value?.manufacturer.trim() ?? '';
    final maker = ownMaker.isNotEmpty ? ownMaker : _fallbackMaker;
    final testDone = _ctrl.isDone(DriverReadyItem.testRing);
    return ListView(
      padding: EdgeInsets.fromLTRB(DS.s(16), DS.gv(8), DS.s(16), DS.gv(28)),
      children: [
        if (missed) ...[const _MissedLine(), Gap.v(12)],
        if (probeFailed)
          TaxiStateCircle(
            key: const ValueKey('ready_probe_failed'),
            art: ListingArt.warning,
            title: DriverReadyStrings.probeFailedTitle,
            body: DriverReadyStrings.probeFailedBody,
            action: DriverReadyStrings.retry,
            actionKey: const ValueKey('ready_probe_retry'),
            onAction: () => _ctrl.report(),
          ),
        if (!loaded && !probeFailed)
          Padding(padding: EdgeInsets.symmetric(vertical: DS.gv(24)), child: const Center(child: CircularProgressIndicator())),
        if (loaded) ...[
          _CheckRow(
            key: const ValueKey('ready_row_notifications'),
            title: DriverReadyStrings.notificationsTitle,
            text: _ctrl.isDone(DriverReadyItem.notifications) ? DriverReadyStrings.notificationsDone : DriverReadyStrings.notificationsFix,
            done: _ctrl.isDone(DriverReadyItem.notifications),
            actionKey: const ValueKey('ready_fix_notifications'),
            onFix: _settings.openNotificationSettings,
          ),
          Gap.v(12),
          _CheckRow(
            key: const ValueKey('ready_row_ring'),
            title: DriverReadyStrings.ringTitle,
            text: _ctrl.isDone(DriverReadyItem.ringSound) ? DriverReadyStrings.ringDone : DriverReadyStrings.ringFix,
            done: _ctrl.isDone(DriverReadyItem.ringSound),
            actionKey: const ValueKey('ready_fix_ring'),
            onFix: () => _settings.openRingChannelSettings(TaxiRingNotification.ringChannelId),
          ),
          Gap.v(12),
          if (fullScreenOff) ...[
            _CheckRow(
              key: const ValueKey('ready_row_full_screen'),
              title: RingReadyStrings.fullScreenTitle,
              text: RingReadyStrings.fullScreenFix,
              done: false,
              actionKey: const ValueKey('ready_fix_full_screen'),
              onFix: _settings.openFullScreenIntentSettings,
            ),
            Gap.v(12),
          ],
          _CheckRow(
            key: const ValueKey('ready_row_battery'),
            title: DriverReadyStrings.batteryTitle,
            text: _ctrl.isDone(DriverReadyItem.battery) ? DriverReadyStrings.batteryDone : DriverReadyStrings.batteryFix,
            extra: _ctrl.isDone(DriverReadyItem.battery) ? null : DriverReadyStrings.batteryMakerLine(maker),
            done: _ctrl.isDone(DriverReadyItem.battery),
            actionKey: const ValueKey('ready_fix_battery'),
            onFix: _settings.openBatterySettings,
          ),
          Gap.v(12),
          _CheckRow(
            key: const ValueKey('ready_row_test'),
            title: DriverReadyStrings.testTitle,
            text: testDone ? DriverReadyStrings.testDone : DriverReadyStrings.testFix,
            done: testDone,
          ),
        ],
      ],
    );
  }
}

class _MissedLine extends StatelessWidget {
  const _MissedLine();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('ready_missed_line'),
      padding: EdgeInsets.all(DS.s(14)),
      decoration: BoxDecoration(color: DesignColors.error, borderRadius: DS.circular(18), boxShadow: DS.shadows(Ink3D.softShadow)),
      child: Text(DriverReadyStrings.missedLine, style: Ink3D.text(15, FontWeight.w600, Colors.white, height: 1.35)),
    );
  }
}

/// One check: a round mark, the words, Done or Fix, and Open settings where it can be fixed.
class _CheckRow extends StatelessWidget {
  const _CheckRow({super.key, required this.title, required this.text, required this.done, this.extra, this.actionKey, this.onFix});

  final String title;
  final String text;
  final String? extra;
  final bool done;
  final Key? actionKey;
  final Future<bool> Function()? onFix;

  @override
  Widget build(BuildContext context) {
    final mark = done ? TaxiTagInk.green : DesignColors.error;
    final more = extra;
    return Container(
      padding: EdgeInsets.all(DS.s(14)),
      decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(18), boxShadow: DS.shadows(Ink3D.softShadow)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(done ? Icons.check_circle_rounded : Icons.error_rounded, size: DS.s(26), color: mark),
            Gap.h(12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: Ink3D.text(16, FontWeight.w700, Ink3D.title)),
                Gap.v(2),
                Text(text, style: Ink3D.text(13.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.35)),
                if (more != null) ...[Gap.v(4), Text(more, style: Ink3D.text(12.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0, height: 1.35))],
              ]),
            ),
            Gap.h(8),
            TaxiDotTag(label: done ? RingReadyStrings.done : RingReadyStrings.fix, color: mark),
          ]),
          if (!done && onFix != null) ...[
            Gap.v(10),
            OwnerButton(key: actionKey, label: RingReadyStrings.openSettings, kind: OwnerButtonKind.line, full: true, onTap: () => onFix!()),
          ],
        ],
      ),
    );
  }
}
