import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';

import '../../trip_strings_taxi_status.dart';

enum TaxiStepStage { finding, choosing, booked }

class TaxiStatusSteps extends StatelessWidget {
  const TaxiStatusSteps({super.key, required this.stage});

  final TaxiStepStage stage;

  @override
  Widget build(BuildContext context) {
    final at = stage.index;
    const titles = [TripStringsTaxiStatus.stepFinding, TripStringsTaxiStatus.stepChoose, TripStringsTaxiStatus.stepBooked];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < titles.length; i++)
          Expanded(
            child: _Step(number: i + 1, title: titles[i], state: _stateOf(i, at), before: i > 0, after: i < titles.length - 1),
          ),
      ],
    );
  }

  static _StepState _stateOf(int index, int at) => index < at ? _StepState.done : (index == at ? _StepState.active : _StepState.todo);
}

enum _StepState { done, active, todo }

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.state, required this.before, required this.after});

  final int number;
  final String title;
  final _StepState state;
  final bool before;
  final bool after;

  Widget _line(bool on) => Expanded(child: Container(height: DS.s(2), color: on ? Ink3D.line : Colors.transparent));

  @override
  Widget build(BuildContext context) => Column(
        key: ValueKey('taxi_step_$number'),
        children: [
          Row(children: [_line(before), _Dot(number: number, state: state), _line(after)]),
          Gap.v(4),
          Text(
            title,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: Ink3D.text(10.5, FontWeight.w700, state == _StepState.todo ? Ink3D.grey : Ink3D.title, letterSpacing: 0),
          ),
        ],
      );
}

class _Dot extends StatelessWidget {
  const _Dot({required this.number, required this.state});

  final int number;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final box = DS.s(28);
    final done = state == _StepState.done;
    final active = state == _StepState.active;
    return Container(
      width: box,
      height: box,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? ListingPalette.forest.g1 : (active ? DesignColors.brandNavy : DesignColors.surface),
        border: done || active ? null : Border.all(color: Ink3D.line, width: DS.s(2)),
      ),
      child: done
          ? Icon(Icons.check_rounded, size: DS.s(16), color: DesignColors.onPrimary)
          : Text('$number', style: Ink3D.text(12.5, FontWeight.w700, active ? DesignColors.onPrimary : Ink3D.grey, letterSpacing: 0)),
    );
  }
}
