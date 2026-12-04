import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../../widgets/centered_empty_line.dart';
import '../../owner_core/ui/owner_attention_card.dart';
import '../../owner_core/ui/owner_ui.dart';
import '../strings/taxi_home_strings.dart';
import '../widgets/taxi_widgets.dart';
import 'taxi_driver_home_controller.dart';
import 'taxi_driver_home_screen.dart';
import 'taxi_home_compose.dart';

class TaxiAttentionScreen extends StatelessWidget {
  const TaxiAttentionScreen({super.key, this.controller});

  final TaxiDriverHomeController? controller;

  @override
  Widget build(BuildContext context) {
    final c = controller ?? TaxiDriverHomeController.maybe;
    return Scaffold(
      backgroundColor: OwnerUi.palette.page,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: c == null
                ? _header(null)
                : Obx(() {
                    final dto = c.data;
                    final denied = c.notificationsDenied.value;
                    final total = dto == null ? 0 : TaxiHomeCompose.attentionCount(dto, TaxiHomeCompose.attention(dto, denied: denied), denied: denied);
                    return _header(dto == null ? null : TaxiHomeStrings.attentionPageSub(total));
                  }),
          ),
          Expanded(
            child: c == null
                ? const SizedBox.shrink()
                : Obx(() {
                    final dto = c.data;
                    if (dto == null) return const SizedBox.shrink();
                    final rows = TaxiHomeCompose.attention(dto, denied: c.notificationsDenied.value);
                    final views = TaxiHomeCompose.rowViews(rows, TaxiHomeActions.attention(dto.listing.id), c.now.value, compact: false);
                    return RefreshIndicator(
                      color: OwnerUi.refresh,
                      onRefresh: c.reload,
                      child: ListView(
                        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                        padding: EdgeInsets.only(bottom: DS.s(24) + MediaQuery.viewPaddingOf(context).bottom),
                        children: [
                          if (views.isEmpty) const CenteredEmptyLine(TaxiHomeStrings.nothingNeedsAttention),
                          for (final v in views) _card(v),
                        ],
                      ),
                    );
                  }),
          ),
        ],
      ),
    );
  }

  Widget _header(String? subtitle) => PageHeader3D(tone: OwnerUi.tone, title: TaxiHomeStrings.attentionPageTitle, subtitle: subtitle, onBack: () => Get.back());

  Widget _card(TaxiRowData row) {
    final pill = row.trailing is TaxiPill ? row.trailing as TaxiPill : null;
    return OwnerAttentionCard(
      art: row.art,
      tint: row.tint,
      title: row.title,
      sub: row.sub,
      onTap: row.onTap,
      semantics: row.semantics,
      buttonKey: pill?.key,
      buttonLabel: pill?.label,
      onButton: pill?.onTap,
      busy: pill?.busy ?? false,
    );
  }
}
