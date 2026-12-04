import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../config/user_roles.dart';
import '../controllers/auth_controller.dart';
import '../design/design.dart';
import '../design/extra/account_kit.dart';
import '../design/extra/ext_auth.dart';
import '../features/social/a/onboarding/onboarding_steps.dart';
import '../controllers/location_controller.dart';
import '../features/trip/widgets/hub/hub_art.dart';
import '../features/owner_core/plan/plan_bindings.dart';
import '../models/role_model.dart';
import '../widgets/global_location_gates.dart';
import '../widgets/role_correction_dialog.dart';
import '../widgets/role_option_card.dart';

class RoleSelectScreen extends StatefulWidget {
  const RoleSelectScreen({super.key});

  @override
  State<RoleSelectScreen> createState() => _RoleSelectScreenState();
}

class _RoleSelectScreenState extends State<RoleSelectScreen> {
  final _auth = Get.find<AuthController>();
  List<RoleModel> _roles = const [];
  bool _loading = true;
  String _selectedKey = UserRoleKeys.seeker;
  late final bool _correction;
  late final bool _hasDraft;

  @override
  void initState() {
    super.initState();
    // Pre-main page; permanent so MainScreen's later Get.put reuses this instance.
    if (!Get.isRegistered<LocationController>()) {
      Get.put(LocationController(), permanent: true);
      GlobalLocationGates.notifyReady();
    }
    final args = Get.arguments;
    _correction = args is Map && args['correction'] == true;
    _hasDraft = args is Map && args['hasDraft'] == true;
    _load();
  }

  void _retry() {
    setState(() => _loading = true);
    _load();
  }

  Future<void> _choose() async {
    if (_correction) {
      final kind = _auth.roleKey.value == UserRoleKeys.taxiDriver
          ? 'Taxi'
          : 'Stay';
      final ok = await RoleCorrectionDialog.confirm(
        context,
        kind: kind,
        hasDraft: _hasDraft,
      );
      if (!ok || !mounted) return;
    }
    final result = _correction
        ? await _auth.correctRole(_selectedKey)
        : await _auth.chooseRole(_selectedKey);
    if (result == RoleActionResult.success) PlanBindings.ensure(fresh: true);
    if (result == RoleActionResult.unavailable && mounted) _retry();
  }

  Future<void> _load() async {
    final roles = [...await _auth.fetchRoles()]
      ..removeWhere((r) => _correction && r.key == _auth.roleKey.value)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    if (!mounted) return;
    setState(() {
      _roles = roles;
      if (roles.isNotEmpty && !roles.any((r) => r.key == _selectedKey)) {
        _selectedKey =
            !_correction && roles.any((r) => r.key == UserRoleKeys.seeker)
            ? UserRoleKeys.seeker
            : roles.first.key;
      }
      _loading = false;
    });
  }

  // The one-time correction (before submit): plain page; the first-time pick keeps the onboarding look.
  Widget _correctionPage() {
    final List<Widget> rows;
    if (_loading) {
      rows = const [AuthRoleSkeleton(plain: true), AuthRoleSkeleton(plain: true)];
    } else {
      rows = [
        for (final role in _roles)
          RoleOptionCard(
            role: role,
            selected: role.key == _selectedKey,
            onTap: () => setState(() => _selectedKey = role.key),
          ),
      ];
    }
    return KitStatusBar(
      lightIcons: false,
      child: Scaffold(
        backgroundColor: AuthInk.page,
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: FlowLook.pageGradient()),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafeArea(
                  bottom: false,
                  child: StackedPageHeader(title: 'Select your role', subtitle: 'One-time change.', onBack: () => Get.back()),
                ),
                Expanded(
                  child: !_loading && _roles.isEmpty
                      ? Center(child: SingleChildScrollView(child: RoleLoadError(onRetry: _retry, plain: true)))
                      : AuthRoleDescLines(
                          descriptions: [for (final role in _roles) role.description],
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: DS.insets(l: 18, t: 16, r: 18, b: 12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: DS.gv(12), children: rows),
                          ),
                        ),
                ),
                PinnedBar(
                  dock: false,
                  children: [
                    Obx(() {
                      final busy = _auth.isLoading.value;
                      return GradientPillButton(
                        key: OnbBottom.buttonKey,
                        tone: ListingTone.indigo,
                        label: 'Continue',
                        loading: busy,
                        offColor: DesignColors.progressTrack,
                        offLabelColor: Form3D.todoText,
                        onTap: _loading || _roles.isEmpty || busy ? null : _choose,
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_correction) return _correctionPage();
    final Widget list;
    if (_loading) {
      list = const Column(children: [AuthRoleSkeleton(), AuthRoleSkeleton(), AuthRoleSkeleton()]);
    } else if (_roles.isEmpty) {
      list = RoleLoadError(onRetry: _retry);
    } else {
      list = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _roles.length; i++) ...[
            if (i > 0) Gap.v(12),
            RoleOptionCard(
              onboarding: true,
              role: _roles[i],
              selected: _roles[i].key == _selectedKey,
              onTap: () => setState(() => _selectedKey = _roles[i].key),
            ),
          ],
        ],
      );
    }
    return PopScope(
      canPop: false,
      child: OnbShell.hero(
        art: HubArt.travelingCouple,
        artHeight: 132,
        haloSize: 150,
        heroTop: 212,
        titleSize: 22,
        side: 18,
        sheetColor: OnbLook.tint,
        segments: ObLook.travellerSegments,
        segment: ObLook.segRole,
        title: 'Select your role',
        sub: _selectedKey == UserRoleKeys.seeker
                ? 'A later change needs approval.'
                : 'You can change this once, before you submit.',
        onBack: null,
        body: list,
        footer: Obx(() {
          final busy = _auth.isLoading.value;
          final disabled = _loading || _roles.isEmpty || busy;
          return OnbBottom(
            side: 18,
            label: 'Continue',
            loading: busy,
            enabled: !disabled,
            onTap: _choose,
          );
        }),
      ),
    );
  }
}
