import 'package:flutter/material.dart';
import '../models/taxi_ways_models.dart';
import 'way_plan_stack_card.dart';

class WayPlanRibbonCard extends StatelessWidget {
  final WayPlan plan;
  final int planIndex;
  final String? bestReason;
  final VoidCallback onOpen;
  final Map<int, WayDriver> chosen;
  final int people;
  final void Function(WayLeg leg)? onChangeDriver;

  const WayPlanRibbonCard({
    super.key,
    required this.plan,
    required this.planIndex,
    required this.onOpen,
    this.bestReason,
    this.chosen = const {},
    this.people = 1,
    this.onChangeDriver,
  });

  @override
  Widget build(BuildContext context) => WayPlanStackCard(
        plan: plan,
        planIndex: planIndex,
        bestReason: bestReason,
        onOpen: onOpen,
        chosen: chosen,
        people: people,
        onChangeDriver: onChangeDriver,
      );
}
