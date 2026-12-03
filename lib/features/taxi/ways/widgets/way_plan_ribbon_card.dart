import 'package:flutter/material.dart';
import '../models/taxi_ways_models.dart';
import 'way_plan_stack_card.dart';

class WayPlanRibbonCard extends StatelessWidget {
  final WayPlan plan;
  final int planIndex;
  final String? bestReason;
  final VoidCallback onOpen;

  const WayPlanRibbonCard({
    super.key,
    required this.plan,
    required this.planIndex,
    required this.onOpen,
    this.bestReason,
  });

  @override
  Widget build(BuildContext context) => WayPlanStackCard(
        plan: plan,
        planIndex: planIndex,
        bestReason: bestReason,
        onOpen: onOpen,
      );
}
