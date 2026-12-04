import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../../controllers/app_version_controller.dart';
import '../../../../../design/design.dart';
import '../../../../../screens/profile_screen.dart';
import '../../../../buddy/shared/widgets/buddy_page.dart';
import '../../profile/profile_look.dart';
import '../../widgets/social_section_card.dart';
import 'pages_strings.dart';
import 'settings_pages.dart';

/// G6: logo, name, version (from [AppVersionController]), tagline, legal links, Rate the app, footer.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const Key versionKey = ValueKey('about_version');

  static String? versionName() => Get.isRegistered<AppVersionController>() ? AppVersionController.to.installedVersionName : null;

  static String? buildNumber() {
    if (!Get.isRegistered<AppVersionController>()) return null;
    final b = AppVersionController.to.installedBuild;
    return b > 0 ? '$b' : null;
  }

  @override
  Widget build(BuildContext context) {
    final v = versionName();
    final chevron = Icon(Icons.chevron_right_rounded, size: DS.s(22), color: DesignColors.textDisabled);
    return BuddyPage(
      title: PagesStrings.aboutTitle,
      header: const PlainHeader(title: PagesStrings.aboutTitle),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Gap.v(30),
          Center(
            child: Container(
              width: DS.s(96),
              height: DS.s(96),
              decoration: BoxDecoration(gradient: ProfileLook.tone.gradient, borderRadius: DS.circular(26), boxShadow: ProfileLook.fabGlow(ProfileLook.tone)),
              child: const Center(child: ExcludeSemantics(child: Art3D(asset: ListingArt.luggage, size: 64))),
            ),
          ),
          Gap.v(16),
          Text(PagesStrings.appName, textAlign: TextAlign.center, style: Ink3D.text(24, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
          if (v != null)
            Text(PagesStrings.version(v, buildNumber()), key: versionKey, textAlign: TextAlign.center, style: Ink3D.text(13.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          Padding(
            padding: DS.gapInsets(l: 40, t: 10, r: 40, b: 4),
            child: Text(PagesStrings.tagline, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0)),
          ),
          LabeledRowsSection(children: [
            IconRow3D(art: ListingArt.clipboard, title: PagesStrings.privacy, trailing: chevron, onTap: ProfileActions.openPrivacy),
            IconRow3D(art: ListingArt.clipboard, title: PagesStrings.terms, divider: true, trailing: chevron, onTap: ProfileActions.openTerms),
            IconRow3D(art: ListingArt.shield, title: PagesStrings.guidelinesTitle, divider: true, trailing: chevron, onTap: SettingsPages.openGuidelines),
            IconRow3D(art: ListingArt.star, title: PagesStrings.rate, divider: true, trailing: chevron, onTap: ProfileActions.rateApp),
          ]),
          Padding(
            padding: DS.gapInsets(t: 22, b: 16),
            child: Text(PagesStrings.footer, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, height: 1.6, letterSpacing: 0)),
          ),
        ],
      ),
    );
  }
}
