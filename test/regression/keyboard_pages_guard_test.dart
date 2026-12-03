import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// FIX-4c: pages never resize for the keyboard (only the pinned footer rides it through KeyboardDock), page layouts
// never flip on the keyboard, and autofocus never opens the keyboard while a route is still sliding in.

Map<String, List<String>> _lib() => {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        f.path.replaceAll('\\', '/'): f.readAsLinesSync(),
    };

String _code(String line) {
  final i = line.indexOf('//');
  return i < 0 ? line : line.substring(0, i);
}

// Pages with inputs (or under input sheets) that must keep a still page behind the keyboard.
const _stillPages = [
  'lib/design/extra/ext_create_flow.dart',
  'lib/features/stay/setup/stay_basic_details_screen.dart',
  'lib/features/taxi/setup/taxi_vehicle_screen.dart',
  'lib/design/extra/onboarding_kit.dart',
  'lib/screens/basic_details_screen.dart',
  'lib/features/social/c/chat/dm_room_screen.dart',
  'lib/features/buddy/shared/widgets/buddy_page.dart',
  'lib/features/buddy/expenses/widgets/expense_sheet.dart',
  'lib/features/stay_owner/quotation/screens/quote_form_screen.dart',
  'lib/features/stay_owner/quotation/screens/quote_business_screen.dart',
  'lib/features/stay_owner/live_edit/stay_live_edit_screen.dart',
  'lib/features/stay/setup/my_stays_screen.dart',
  'lib/features/stay/setup/stay_share_details_screen.dart',
  'lib/features/jobs/screens/post_job_screen.dart',
  'lib/screens/plans_billing_screen.dart',
  'lib/screens/chats_list_screen.dart',
  'lib/features/social/a/settings/pages/send_feedback_screen.dart',
  'lib/features/outings/edit/outing_edit_screen.dart',
  'lib/features/explore/search/explore_search_screen.dart',
  'lib/features/explore/search/place_search_page.dart',
  'lib/features/friends/screens/friends_screen.dart',
  'lib/features/friends/screens/new_chat_screen.dart',
  'lib/features/social/a/edit/edit_profile_screen.dart',
];

// A still page may build on a shared still host (both hosts' own files are listed above) instead of its own Scaffold.
const _stillHosts = {'BuddyPage(': 'lib/features/buddy/shared/widgets/buddy_page.dart', 'OnbShell(': 'lib/design/extra/onboarding_kit.dart', 'OnbShell.': 'lib/design/extra/onboarding_kit.dart'};

// The only places that may read the live keyboard inset: the shared keyboard widgets and the sheet host.
const _insetReaders = {
  'lib/design/extra/app_sheet.dart',
  'lib/design/extra/dock_inset.dart',
  'lib/design/extra/dialog_3d.dart',
  'lib/design/extra/ext_auth.dart',
  'lib/design/extra/ext_create_flow.dart',
  // Create flow rule 4 (owner mock): the About chips leave the dock when the room is too small.
  'lib/features/outings/create/steps/about_step.dart',
};

// Files allowed to pass `autofocus: true`: every one goes to a widget that defers the focus to the end of the route
// animation (PillField, SheetSearchField, GateSearchBar, BigInputField, DeferredAutofocus), or to the OTP field that
// appears after a tap on a page already open.
const _autofocusSites = {
  'lib/features/friends/find/username_entry_sheet.dart',
  'lib/features/outings/edit/outing_edit_screen.dart',
  'lib/features/social/a/edit/edit_profile_sheets.dart',
  'lib/features/stay/setup/my_stays_screen.dart',
  'lib/features/stay_owner/hub/stay_edit_price_sheet.dart',
  'lib/features/stay_owner/live_edit/stay_live_edit_screen.dart',
  'lib/features/stay_owner/quotation/widgets/quote_name_change_sheet.dart',
  'lib/features/taxi_driver/hub/taxi_hub_sheets.dart',
  'lib/screens/profile_screen.dart',
  'lib/screens/phone_verify_screen.dart',
  'lib/widgets/location_search_sheet.dart',
};

void main() {
  final lib = _lib();

  test('pages with inputs keep the page still: resizeToAvoidBottomInset false on every Scaffold', () {
    for (final path in _stillPages) {
      final lines = lib[path];
      expect(lines, isNotNull, reason: path);
      final scaffolds = lines!.where((l) => RegExp(r'\bScaffold\(').hasMatch(_code(l))).length;
      final still = lines.where((l) => _code(l).contains('resizeToAvoidBottomInset: false')).length;
      expect(still, greaterThanOrEqualTo(scaffolds), reason: '$path: every Scaffold keeps resizeToAvoidBottomInset: false');
      final hosted = _stillHosts.entries.any((h) => _stillPages.contains(h.value) && lines.any((l) => _code(l).contains(h.key)));
      expect(scaffolds > 0 || hosted, isTrue, reason: '$path: own Scaffold or a shared still host (${_stillHosts.keys.join(', ')})');
    }
  });

  test('no page or feature widget reads the keyboard inset itself (layouts never flip on the keyboard)', () {
    final offenders = <String>[
      for (final e in lib.entries)
        if (!_insetReaders.contains(e.key))
          for (var i = 0; i < e.value.length; i++)
            if (RegExp(r'viewInsets').hasMatch(_code(e.value[i]))) '${e.key}:${i + 1}',
    ];
    expect(offenders, isEmpty, reason: 'ride the keyboard with KeyboardDock and shield the body with KeyboardShield');
  });

  test('autofocus only through widgets that wait for the route animation', () {
    final offenders = <String>[
      for (final e in lib.entries)
        if (!_autofocusSites.contains(e.key))
          for (var i = 0; i < e.value.length; i++)
            if (_code(e.value[i]).contains('autofocus: true')) '${e.key}:${i + 1}',
    ];
    expect(offenders, isEmpty, reason: 'use PillField/SheetSearchField/BigInputField autofocus, DeferredAutofocus or AppSheet.focusWhenOpen');
  });

  test('BigInputField and the place picker defer their focus to the end of the route animation', () {
    final kit = lib['lib/design/extra/ext_create_flow.dart']!.join('\n');
    expect(kit, contains('AppSheet.focusWhenOpen(context, _focus)'));
    expect(RegExp(r'autofocus:\s*widget\.autofocus').hasMatch(kit), isFalse, reason: 'no raw TextField autofocus in BigInputField');
    final picker = lib['lib/features/social/a/edit/place_picker_sheet.dart']!.join('\n');
    expect(picker, contains('AppSheet.focusWhenOpen(context, _focus)'));
    expect(picker.contains('autofocus: true'), isFalse);
  });
}
