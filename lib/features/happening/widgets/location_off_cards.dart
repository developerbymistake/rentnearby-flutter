import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../widgets/location_gate_actions.dart';
import '../happening_strings.dart';
import 'teleport_banner.dart';

/// L1 location off (mock section 6): the panda card under People Near You and the white card under Events Near You
/// with the button of the global GPS gate (Enable Location or Open Settings).
class LocationOffCards extends StatelessWidget {
  const LocationOffCards({super.key, required this.action});

  final GateAction action;

  static const Key cardsKey = ValueKey('happening_location_off');
  static const Key buttonKey = ValueKey('happening_location_button');

  @override
  Widget build(BuildContext context) {
    return Column(
      key: cardsKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const TitleRow3D(title: HappeningStrings.peopleTitle),
        Container(
          margin: DS.insets(l: 18, r: 18),
          padding: DS.insets(l: 18, t: 26, r: 18, b: 26),
          decoration: BoxDecoration(gradient: HappeningLook.pale, borderRadius: DS.circular(24)),
          child: Row(
            children: [
              Container(
                width: DS.s(96),
                height: DS.s(96),
                decoration: BoxDecoration(color: HappeningLook.greenHalo, shape: BoxShape.circle),
                child: const OverflowBox(
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: ExcludeSemantics(child: Art3D(asset: ListingArt.panda, size: 100, shadowOffset: Offset(4, 6), shadowBlur: 5)),
                ),
              ),
              SizedBox(width: DS.gh(14)),
              Expanded(
                child: Text(HappeningStrings.locPeople, maxLines: 4, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w600, Ink3D.title, height: 1.4, letterSpacing: 0)),
              ),
            ],
          ),
        ),
        const TitleRow3D(title: HappeningStrings.events),
        Container(
          margin: DS.insets(l: 18, r: 18),
          padding: DS.insets(l: 20, t: 34, r: 20, b: 26),
          decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(26), boxShadow: DS.shadows(Ink3D.softShadow)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: DS.s(60),
                height: DS.s(60),
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: HappeningLook.green, width: DS.s(2))),
                child: Container(width: DS.s(14), height: DS.s(14), decoration: BoxDecoration(color: HappeningLook.green, shape: BoxShape.circle)),
              ),
              SizedBox(height: DS.gv(22)),
              Text(HappeningStrings.locTitle, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, height: 1.22, letterSpacing: 0)),
              SizedBox(height: DS.gv(6)),
              Text(HappeningStrings.locLine, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(13.5, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0)),
              SizedBox(height: DS.gv(20)),
              GradientPillButton(key: buttonKey, tone: ListingTone.indigo, label: action.label, onTap: action.onTap, height: 48),
            ],
          ),
        ),
      ],
    );
  }
}
