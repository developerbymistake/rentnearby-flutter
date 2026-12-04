import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/app_routes.dart';
import '../../../../controllers/plan_controller.dart';
import '../../../../design/design.dart';
import '../../../owner_core/ui/owner_ui.dart';
import '../../../stay/setup/stay_setup_controller.dart';
import '../../strings/stay_quote_strings.dart';
import '../../widgets/stay_widgets.dart';
import 'quote_line_card.dart';
import 'quote_plain_rows.dart';
import 'quote_usage_line.dart';

// Home entry: New quotation opens a blank form for any guest; only for an approved stay, count from /plans/me.
class QuoteHomeCard extends StatelessWidget {
  const QuoteHomeCard({super.key, this.approved});

  final bool Function()? approved;

  static final RxInt _tick = 0.obs;

  static bool _approved() =>
      Get.isRegistered<StaySetupController>() && Get.find<StaySetupController>().stay.value?.isApproved == true;

  static void openList() => Get.toNamed(AppRoutes.stayQuotations);

  static void newQuotation() => Get.toNamed(AppRoutes.stayQuotationEdit, arguments: const {'new': true});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<StaySetupController>() && approved == null) return const SizedBox.shrink();
    return Obx(() {
      _tick.value;
      if (Get.isRegistered<PlanController>()) Get.find<PlanController>().myPlan.value;
      if (Get.isRegistered<StaySetupController>()) Get.find<StaySetupController>().stay.value;
      if (!(approved ?? _approved)()) return const SizedBox.shrink();
      final view = QuoteUsageSource.view();
      return Container(
        margin: DS.insets(l: 18, t: 22, r: 18),
        padding: DS.all(14),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: OwnerUi.radius, boxShadow: OwnerUi.shadow),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(StayQuoteStrings.title, style: QuoteText.head)),
            Text(StayQuoteStrings.homeSub, style: QuoteText.small),
            Text(QuoteHomeStrings.anyGuest, style: QuoteText.small),
            Gap.v(8),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${StayQuoteStrings.thisMonth} '),
                TextSpan(text: view.countLine, style: QuoteText.label),
              ]),
              style: QuoteText.small.copyWith(color: Ink3D.sub),
            ),
            Gap.v(10),
            Row(children: [
              Expanded(flex: 2, child: StayPill(label: StayQuoteStrings.newQuotation, kind: StayPillKind.forest, expand: true, onTap: newQuotation)),
              Gap.h(10),
              Expanded(child: StayPill(label: QuoteHomeStrings.seeAll, kind: StayPillKind.outline, expand: true, onTap: openList)),
            ]),
          ],
        ),
      );
    });
  }
}
