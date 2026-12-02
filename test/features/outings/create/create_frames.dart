import 'package:bakhli/features/events/event_location_gate.dart';
import 'package:bakhli/features/outings/create/outing_create_screen.dart';
import 'package:bakhli/features/outings/create/outing_draft.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/owner_core/plan/plan_card_state.dart';
import 'package:flutter/material.dart';

import 'create_test_kit.dart';

/// One mock frame of `create_plan_mock.html` as a create-flow state: the stored draft it opens from, the creator facts
/// and the phone location. Shared by the widget tests and the golden tests (file names = frame ids).
class CreateFrame {
  const CreateFrame(this.id, this.kind,
      {this.draft, this.gender = 'Male', this.plus = false, this.state = PlanCardState.free, this.pending = false, this.paused = false, this.location, this.nearest = true, this.text = false});

  final String id;
  final OutingKind kind;
  final OutingDraft Function(OutingDraft fresh)? draft;
  final String? gender;
  final bool plus;
  final PlanCardState state;
  final bool pending;
  final bool paused;
  final FakeLocation Function()? location;
  final bool nearest;

  /// A text step: the golden is taken with the keyboard closed and open.
  final bool text;

  CreateRig rig() {
    final r = CreateRig(
      kind,
      facts: FakeFacts(gender: gender, plus: plus, state: state, pending: pending, paused: paused),
      location: location?.call(),
      server: fakeServer(nearest: nearest),
    );
    final d = draft;
    if (d != null) {
      r.box.data['${r.user}:${kind.wire}'] = {
        'savedAt': DateTime.now().toUtc().toIso8601String(),
        'draft': d(OutingDraft.fresh(kind, clientTripId: 'ffffffff-ffff-4fff-8fff-ffffffffffff')).toStore(),
      };
    }
    return r;
  }

  Widget screen([CreateRig? r]) => OutingCreateScreen(kind: kind, controller: (r ?? rig()).controller(), onMakePlan: () {});
}

const _city = OutingCity(key: 210000001, name: 'Nainital', state: 'Uttarakhand');
const _place = EventPlaceDraft(
  name: 'Tallital Boat Club',
  detail: 'Boat club, Nainital',
  spotId: 's1',
  latitude: 29.380,
  longitude: 79.463,
  placeRef: 'ref',
);

OutingDraft _plan(OutingDraft d, int step) => d.copyWith(
      step: step,
      city: _city,
      title: 'Nainital trip',
      dateMode: OutingDateMode.exact,
      start: DateTime(2026, 12, 6),
      end: DateTime(2026, 12, 8),
      seats: 6,
      visibility: step > 5 ? OutingVisibility.public : null,
    );

OutingDraft _event(OutingDraft d, int step) => d.copyWith(
      step: step,
      city: _city,
      place: _place,
      title: step > 1 ? 'Sunday lake clean-up' : '',
      eventDate: step > 2 ? DateTime(2026, 12, 7) : null,
      eventMinutes: step > 2 ? 18 * 60 : null,
      seats: 20,
      visibility: step > 5 ? OutingVisibility.public : null,
    );

final List<CreateFrame> createFrames = [
  const CreateFrame('1', OutingKind.plan, text: true),
  CreateFrame('2', OutingKind.plan, draft: (d) => _plan(d, 1), text: true),
  CreateFrame('3', OutingKind.plan, draft: (d) => _plan(d, 2).copyWith(clearRange: true)),
  CreateFrame('4', OutingKind.plan, draft: (d) => _plan(d, 2).copyWith(dateMode: OutingDateMode.rough, months: 2)),
  CreateFrame('5', OutingKind.plan, draft: (d) => _plan(d, 3)),
  CreateFrame('6', OutingKind.plan, draft: (d) => _plan(d, 4)),
  CreateFrame('6b', OutingKind.plan, draft: (d) => _plan(d, 4), gender: 'Female'),
  CreateFrame('6c', OutingKind.plan, draft: (d) => _plan(d, 4), gender: ''),
  CreateFrame('L9-pending', OutingKind.plan, draft: (d) => _plan(d, 4), gender: 'Female', pending: true),
  CreateFrame('L9-paused', OutingKind.plan, draft: (d) => _plan(d, 4), gender: 'Female', state: PlanCardState.onHold, paused: true),
  CreateFrame('7', OutingKind.plan, draft: (d) => _plan(d, 5).copyWith(visibility: OutingVisibility.public)),
  CreateFrame('8', OutingKind.plan, draft: (d) => _plan(d, 6), text: true),
  CreateFrame('E1', OutingKind.event, location: () => FakeLocation(access0: LocationAccess.notAsked)),
  CreateFrame('E1b', OutingKind.event, location: () => FakeLocation(access0: LocationAccess.denied)),
  const CreateFrame('E1c', OutingKind.event, nearest: false),
  CreateFrame('E2', OutingKind.event, draft: (d) => _event(d, 0), text: true),
  CreateFrame('E3', OutingKind.event, draft: (d) => _event(d, 1), text: true),
  CreateFrame('E4', OutingKind.event, draft: (d) => _event(d, 2).copyWith(eventDate: DateTime(2026, 12, 7), eventMinutes: 18 * 60)),
  CreateFrame('E5', OutingKind.event, draft: (d) => _event(d, 3)),
  CreateFrame('E6', OutingKind.event, draft: (d) => _event(d, 4)),
  CreateFrame('E7', OutingKind.event, draft: (d) => _event(d, 5).copyWith(visibility: OutingVisibility.public)),
  CreateFrame('E8', OutingKind.event, draft: (d) => _event(d, 6), text: true),
];

CreateFrame frame(String id) => createFrames.firstWhere((f) => f.id == id);

/// Field of a text frame (for the keyboard probe and the open-keyboard golden).
const Map<String, Key> frameFields = {
  '1': ValueKey('city_search'),
  '2': ValueKey('name_field'),
  '8': ValueKey('about_field'),
  'E2': ValueKey('place_search'),
  'E3': ValueKey('name_field'),
  'E8': ValueKey('about_field'),
};
