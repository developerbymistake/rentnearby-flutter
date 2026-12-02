import 'dart:async';

import 'package:flutter/material.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../outings/outing_look.dart';
import '../explore_nav.dart';
import 'city_plans_controller.dart';
import 'plans_results_tab.dart';
import 'search_strings.dart';

/// S7 "`<City>` Plans" (a destination tile): back + title, one column of plan and event cards, NO tabs, NO filter. An empty
/// answer shows only the header (hide rule).
class CityPlansScreen extends StatefulWidget {
  const CityPlansScreen({super.key, this.city, this.controller});

  /// Tests pass the city and the controller; the route reads them from `ExploreNav`.
  final ExploreCityArg? city;
  final CityPlansController? controller;

  static const Key headerKey = ValueKey('city_plans_header');

  @override
  State<CityPlansScreen> createState() => _CityPlansScreenState();
}

class _CityPlansScreenState extends State<CityPlansScreen> {
  ExploreCityArg? _city;
  CityPlansController? _c;

  @override
  void initState() {
    super.initState();
    final city = widget.city ?? ExploreNav.cityOf();
    _city = city;
    if (city == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
      return;
    }
    final c = widget.controller ?? CityPlansController(cityKey: city.cityKey);
    _c = c;
    unawaited(c.open());
  }

  @override
  Widget build(BuildContext context) {
    final city = _city;
    final c = _c;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: DesignColors.brandTint,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: OutingLook.pageGradient()),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
            child: city == null || c == null
                ? const SizedBox.expand()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SafeArea(
                        bottom: false,
                        child: TopBar3D(
                          key: CityPlansScreen.headerKey,
                          tone: OutingLook.plan,
                          title: SearchStrings.cityPlans(city.name),
                          onBack: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                      Expanded(child: PlansResultsTab(controller: c)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
