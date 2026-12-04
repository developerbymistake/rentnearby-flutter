import 'package:flutter/material.dart';

import '../../../../widgets/location_switch_sheet.dart';
import '../social_strings_a.dart';

class PickedHome {
  const PickedHome({required this.city, required this.state});

  final String city;
  final String state;

  String get label => state.isEmpty ? city : '$city, $state';
}

abstract final class HomeCitySheet {
  static Future<PickedHome?> pick(BuildContext context) async {
    final p = await LocationSwitchSheet.pick(context, title: SocialStringsA.pickHomeTitle);
    if (p == null) return null;
    return PickedHome(city: p.name, state: p.stateName ?? '');
  }
}
