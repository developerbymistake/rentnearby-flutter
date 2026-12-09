import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../profile/profile_strings.dart';
import '../social_strings_a.dart';
import 'onboarding_controller.dart';
import 'onboarding_steps.dart';

/// The chosen languages as small plain chips, wrapped under the field.
class LanguageChips extends StatelessWidget {
  const LanguageChips({super.key, required this.languages});

  final List<String> languages;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: DS.s(8),
    runSpacing: DS.s(8),
    children: [
      for (final l in languages)
        Container(
          padding: DS.sym(h: 12, v: 5),
          decoration: BoxDecoration(
            color: Form3D.wash(ListingTone.indigo, 0.11),
            borderRadius: DS.circular(20),
          ),
          child: Text(
            l,
            maxLines: 1,
            style: Ink3D.text(
              13,
              FontWeight.w600,
              OnbLook.navy,
              letterSpacing: 0,
            ),
          ),
        ),
    ],
  );
}

/// Bottom sheet that picks 1 to [SocialLanguages.max] languages; pops the list on Done, null when dismissed.
class LanguagesSheet extends StatefulWidget {
  const LanguagesSheet({super.key, required this.selected});

  final List<String> selected;

  static const Key doneKey = ValueKey('ob_languages_done');
  static Key chipKey(String language) => ValueKey('ob_language_$language');

  static Future<List<String>?> pick(
    BuildContext context, {
    required List<String> selected,
  }) => AppSheet.show<List<String>>(
    context,
    backgroundColor: Colors.transparent,
    barrierColor: DesignColors.scrim,
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => LanguagesSheet(selected: selected),
  );

  @override
  State<LanguagesSheet> createState() => _LanguagesSheetState();
}

class _LanguagesSheetState extends State<LanguagesSheet> {
  late final Set<String> _picked = widget.selected.toSet();

  void _toggle(String l) => setState(() {
    if (!_picked.remove(l) && _picked.length < SocialLanguages.max)
      _picked.add(l);
  });

  @override
  Widget build(BuildContext context) {
    final radius = Radius.circular(DS.radius(32));
    final full = _picked.length >= SocialLanguages.max;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.only(topLeft: radius, topRight: radius),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            DS.s(22),
            DS.s(12),
            DS.s(22),
            DS.s(14) + MediaQuery.viewPaddingOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: DS.s(44),
                  height: DS.s(5),
                  decoration: BoxDecoration(
                    color: ObLook.grabber,
                    borderRadius: DS.circular(3),
                  ),
                ),
              ),
              Gap.v(14),
              Semantics(
                header: true,
                child: Text(
                  SocialStringsA.languagesSheetTitle,
                  textAlign: TextAlign.center,
                  style: Ink3D.text(
                    18,
                    FontWeight.w700,
                    Ink3D.title,
                    letterSpacing: 0,
                  ),
                ),
              ),
              Gap.v(4),
              Text(
                SocialStringsA.languagesPick(
                  _picked.length,
                  SocialLanguages.max,
                ),
                textAlign: TextAlign.center,
                style: OnbLook.subStyle,
              ),
              Gap.v(16),
              Flexible(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: DS.s(7),
                    runSpacing: DS.s(7),
                    children: [
                      for (final l in SocialLanguages.all)
                        ChoicePill(
                          key: LanguagesSheet.chipKey(l),
                          tone: ListingTone.indigo,
                          label: l,
                          selected: _picked.contains(l),
                          check: true,
                          enabled: _picked.contains(l) || !full,
                          onTap: () => _toggle(l),
                        ),
                    ],
                  ),
                ),
              ),
              Gap.v(14),
              OnbPrimaryButton(
                key: LanguagesSheet.doneKey,
                label: ProfileStrings.done,
                enabled: _picked.isNotEmpty,
                onTap: () => Navigator.of(
                  context,
                ).pop(SocialLanguages.all.where(_picked.contains).toList()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
