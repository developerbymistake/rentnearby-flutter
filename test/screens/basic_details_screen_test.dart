import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/basic_details_strings.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_auth.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_controller.dart' show ProfileRules;
import 'package:bakhli/features/social/a/onboarding/onboarding_steps.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/models/user_model.dart';
import 'package:bakhli/screens/basic_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../support/keyboard_probe.dart';

import '../support/onboarding_walk.dart';
import '../support/owner_fakes.dart';
import '../support/page_keyboard_probe.dart';
import '../support/real_phone.dart';

const _phone = '9876543210';
const _username = 'Bakhli#48291736';

// Records every argument so "name only" can be checked; on success the session user is a name-only new account.
class _Auth extends AuthController {
  final calls = <Map<String, Object?>>[];
  bool createOk = true;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<bool> createOnboardingAccount({
    required String phone,
    required String name,
    String? gender,
    int? birthMonth,
    int? birthYear,
    List<String>? interests,
    List<String>? skills,
    String? about,
    String? homeCityName,
    String? homeStateName,
  }) async {
    calls.add({
      'phone': phone,
      'name': name,
      'gender': gender,
      'birthMonth': birthMonth,
      'birthYear': birthYear,
      'interests': interests,
      'skills': skills,
      'about': about,
      'homeCityName': homeCityName,
      'homeStateName': homeStateName,
    });
    if (!createOk) return false;
    user.value = UserModel(id: 'new', phoneNumber: phone, name: name, username: _username, createdAt: DateTime(2026), roleConfirmed: false, profileCompleted: false);
    return true;
  }
}

late _Auth _auth;

void _setup() {
  Get.testMode = true;
  Get.put<TabConfigController>(FakeTabs());
  _auth = _Auth();
  Get.put<AuthController>(_auth);
  _auth.signupUsername.value = _username;
}

final _pages = [
  for (final r in [AppRoutes.roleSelect, AppRoutes.onboarding, AppRoutes.main, AppRoutes.login, AppRoutes.profilePhoto])
    GetPage(name: r, page: () => Scaffold(body: Text('page $r'))),
];

Future<void> _open(WidgetTester t, {Size size = phoneSize, double scale = 1.0, DateTime Function()? clock}) async {
  await pumpPhone(t, const SizedBox(), size: size, textScale: scale, toastHost: true, pages: _pages);
  Get.to<void>(() => BasicDetailsScreen(clock: clock), arguments: {'phone': _phone}, transition: Transition.noTransition, duration: Duration.zero);
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
  await settlePhone(t);
}

Future<void> _tapStart(WidgetTester t) async {
  await t.ensureVisible(OnboardingWalk.finish);
  await t.pump();
  await t.tap(OnboardingWalk.finish, warnIfMissed: false);
  await t.pump();
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await t.pump(const Duration(milliseconds: 600));
}

Future<void> _drain(WidgetTester t) async {
  await t.pump(const Duration(seconds: 5));
  await t.pump(const Duration(seconds: 1));
}

OnbPrimaryButton _button(WidgetTester t) => t.widget<OnbPrimaryButton>(OnboardingWalk.finish);

void main() {
  setUpAll(() async {
    await initTestStorage('basic_details');
    await loadRealFonts();
  });
  tearDown(Get.reset);

  for (final (size, scale) in [(phoneSize, 1.0), (const Size(320, 700), 1.3)]) {
    testWidgets('renders Fill basic details, name, gender and birth, no phone card, no username ($size, $scale)', (t) async {
      _setup();
      await _open(t, size: size, scale: scale);
      expect(find.text(BasicDetailsStrings.title), findsOneWidget);
      expect(find.text(BasicDetailsStrings.subtitle), findsOneWidget);
      expect(find.text(BasicDetailsStrings.button), findsOneWidget);
      expect(find.text('${BasicDetailsStrings.fullName} *'), findsOneWidget, reason: 'required field');
      final bar = t.widget<OnbProgressBar>(find.byType(OnbProgressBar));
      expect((bar.count, bar.index), (3, 0), reason: 'thin bar, first of 3 segments');
      expect(find.textContaining('Step '), findsNothing);
      expect(find.byKey(OnbHeader.backKey), findsOneWidget, reason: 'back to login until the account exists');
      expect(find.byKey(OnbShell.artKey), findsOneWidget,
          reason: 'hero art like the role step',
        );
      expect(find.text(AuthVerifiedRow.verifiedLabel), findsNothing);
      expect(find.textContaining(_phone), findsNothing);
      expect(find.byType(OnbGroupCard), findsNothing);
      expect(find.text('${SocialStringsA.birth} *'), findsOneWidget);
      expect(find.text(SocialStringsA.birthPrompt), findsOneWidget);
      expect(find.text(SocialStringsA.birthHelp), findsOneWidget);
      expect(find.text(_username), findsNothing);
      expect(find.text('Username'), findsNothing);
      expect(find.byType(GenderRows), findsOneWidget);
      for (final g in ['Male', 'Female', 'Other']) {
        expect(find.byKey(ValueKey('ob_gender_$g')), findsOneWidget);
      }
      expect(find.byKey(OnboardingWalk.basicNameKey), findsOneWidget);
      await _drain(t);
      expect(t.takeException(), isNull);
    });
  }

  for (final (size, scale) in const [(pageProbeSize, pageProbeTextScale), (phoneSize, 1.0)]) {
    testWidgets('keyboard per frame: Get Started rides the keyboard, the caret stays visible ($size, $scale)', (t) async {
      _setup();
      await _open(t, size: size, scale: scale);
      await probePageKeyboardFrames(t, header: find.byKey(OnbHeader.backKey), stepBar: find.byType(OnbProgressBar), cta: OnboardingWalk.finish, field: find.byKey(OnboardingWalk.basicNameKey),
        );
        await _drain(t);
      },
    );
  }

  for (final size in const [pageProbeSize, Size(360, 640)]) {
    testWidgets(
      'keyboard per frame: the art and the sheet keep their top ($size)',
      (t) async {
        _setup();
        await _open(t, size: size);
        final hasArt = find.byKey(OnbShell.artKey).evaluate().isNotEmpty;
        final art = hasArt ? t.getTopLeft(find.byKey(OnbShell.artKey)).dy : 0.0;
        final sheet = t.getTopLeft(find.byKey(OnbShell.sheetKey)).dy;
        await t.showKeyboard(find.byKey(OnboardingWalk.basicNameKey));
        await animateKeyboardInset(
          t,
          onFrame: (_) {
            if (hasArt)
              expect(t.getTopLeft(find.byKey(OnbShell.artKey)).dy, art);
            expect(t.getTopLeft(find.byKey(OnbShell.sheetKey)).dy, sheet);
          },
        );
      await _drain(t);
    });
  }

  testWidgets('Get Started is off with an empty or blank name and a tap creates nothing', (t) async {
    _setup();
    await _open(t);
    expect(_button(t).enabled, isFalse);
    await OnboardingWalk.basicName(t, '   ', gender: null, birth: false);
    expect(_button(t).enabled, isFalse);
    await _tapStart(t);
    expect(_auth.calls, isEmpty);
    expect(find.text(BasicDetailsStrings.title), findsOneWidget);
    await OnboardingWalk.basicName(t, 'Rahul Mehra', gender: null, birth: false);
    expect(_button(t).enabled, isFalse, reason: 'gender is required');
    await _tapStart(t);
    expect(_auth.calls, isEmpty);
    await t.ensureVisible(find.byKey(const ValueKey('ob_gender_Female')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('ob_gender_Female')));
    await t.pump(const Duration(milliseconds: 400));
    expect(_button(t).enabled, isFalse, reason: 'birth is required');
    await _tapStart(t);
    expect(_auth.calls, isEmpty);
    await OnboardingWalk.pickBirth(t);
    expect(_button(t).enabled, isTrue);
    await _drain(t);
  });

  testWidgets('keyboard Done with a name and no gender says what is missing and creates nothing', (t) async {
    _setup();
    await _open(t);
    await t.showKeyboard(find.byKey(OnboardingWalk.basicNameKey));
    await OnboardingWalk.basicName(t, 'Rahul Mehra', gender: null, birth: false);
    await t.showKeyboard(find.byKey(OnboardingWalk.basicNameKey));
    await t.testTextInput.receiveAction(TextInputAction.done);
    await pumpToast(t);
    expect(find.text(BasicDetailsStrings.genderRequired), findsOneWidget);
    expect(_auth.calls, isEmpty);
    expect(find.text(BasicDetailsStrings.title), findsOneWidget);
    await _drain(t);
  });

  testWidgets('keyboard Done with a name and gender but no birth asks for it and creates nothing', (t) async {
    _setup();
    await _open(t);
    await OnboardingWalk.basicName(t, 'Rahul Mehra', birth: false);
    await t.showKeyboard(find.byKey(OnboardingWalk.basicNameKey));
    await t.testTextInput.receiveAction(TextInputAction.done);
    await pumpToast(t);
    expect(find.text(SocialStringsA.birthPrompt), findsNWidgets(2), reason: 'the card and the toast');
    expect(_auth.calls, isEmpty);
    await _drain(t);
  });

  testWidgets('under 18: the line shows, Get Started is off, nothing is created, and another year frees it', (t) async {
    _setup();
    await _open(t, clock: () => DateTime(2026, 6, 15));
    await OnboardingWalk.basicName(t, 'Rahul Mehra', birth: false);
    await t.ensureVisible(find.byKey(BasicDetailsScreen.birthKey));
    await t.tap(find.byKey(BasicDetailsScreen.birthKey));
    await t.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context?.widget, isNot(isA<EditableText>()));
    (t.widget<ListWheelScrollView>(find.byKey(BirthSheet.monthWheelKey)).controller! as FixedExtentScrollController).jumpToItem(11);
    await t.pumpAndSettle();
    await t.tap(find.byKey(BirthSheet.doneKey));
    await t.pumpAndSettle();
    expect(find.text('December 2008'), findsOneWidget);
    expect(find.text(SocialStringsA.adultsOnly), findsOneWidget);
    expect(_button(t).enabled, isFalse);
    await t.showKeyboard(find.byKey(OnboardingWalk.basicNameKey));
    await t.testTextInput.receiveAction(TextInputAction.done);
    await pumpToast(t);
    expect(_auth.calls, isEmpty);
    await _drain(t);
    expect(find.byKey(OnbHeader.backKey), findsOneWidget, reason: 'not stuck: back to login');
    await t.ensureVisible(find.byKey(BasicDetailsScreen.birthKey));
    await t.tap(find.byKey(BasicDetailsScreen.birthKey));
    await t.pumpAndSettle();
    (t.widget<ListWheelScrollView>(find.byKey(BirthSheet.monthWheelKey)).controller! as FixedExtentScrollController).jumpToItem(5);
    await t.pumpAndSettle();
    await t.tap(find.byKey(BirthSheet.doneKey));
    await t.pumpAndSettle();
    expect(find.text('June 2008'), findsOneWidget);
    expect(find.text(SocialStringsA.adultsOnly), findsNothing);
    expect(_button(t).enabled, isTrue);
    await _drain(t);
  });

  for (final (size, scale) in const [(Size(360, 640), 1.0), (Size(360, 640), 1.3), (Size(320, 568), 1.3)]) {
    testWidgets('short phone and large text: name, gender, birth, the sheet and Get Started are all reachable ($size, $scale)', (t) async {
      _setup();
      await _open(t, size: size, scale: scale);
      for (final f in [
        find.byKey(OnboardingWalk.basicNameKey),
        for (final g in ['Male', 'Female', 'Other']) find.byKey(ValueKey('ob_gender_$g')),
        find.byKey(BasicDetailsScreen.birthKey),
      ]) {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        expect(f.hitTestable(), findsOneWidget, reason: '$f');
        expect(t.getRect(f).bottom, lessThanOrEqualTo(t.getRect(OnboardingWalk.finish).top), reason: '$f above Get Started');
      }
      expect(OnboardingWalk.finish.hitTestable(), findsOneWidget);
      await t.tap(find.byKey(BasicDetailsScreen.birthKey));
      await t.pumpAndSettle();
      expect(find.byKey(BirthSheet.doneKey).hitTestable(), findsOneWidget);
      expect(t.getRect(find.byKey(BirthSheet.doneKey)).bottom, lessThanOrEqualTo(size.height));
      await t.tap(find.byKey(BirthSheet.doneKey));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await _drain(t);
    });
  }

  testWidgets('the birth sheet: two wheels, a tap picks a row, closed without Done changes nothing, it reopens on the saved value', (t) async {
    _setup();
    await _open(t, clock: () => DateTime(2026, 6, 15));
    Future<void> openSheet() async {
      await t.ensureVisible(find.byKey(BasicDetailsScreen.birthKey));
      await t.tap(find.byKey(BasicDetailsScreen.birthKey));
      await t.pumpAndSettle();
    }

    ListWheelScrollView wheel(Key k) => t.widget<ListWheelScrollView>(find.byKey(k));
    int row(Key k) => (wheel(k).controller! as FixedExtentScrollController).selectedItem;

    await openSheet();
    expect(find.byType(ListWheelScrollView), findsNWidgets(2));
    await t.tap(find.text('February'));
    await t.pumpAndSettle();
    expect(row(BirthSheet.monthWheelKey), 1);
    await t.tap(find.text('2007'));
    await t.pumpAndSettle();
    expect(row(BirthSheet.yearWheelKey), 2007 - 1940, reason: 'years run 1940 up to the newest adult year');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(BirthSheet), findsNothing);
    expect(find.text(SocialStringsA.birthPrompt), findsOneWidget, reason: 'closed without Done');

    await openSheet();
    await t.tap(find.text('February'));
    await t.pumpAndSettle();
    await t.tap(find.text('2007'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(BirthSheet.doneKey));
    await t.pumpAndSettle();
    expect(find.text('February 2007'), findsOneWidget);

    await openSheet();
    expect((row(BirthSheet.monthWheelKey), row(BirthSheet.yearWheelKey)), (1, 2007 - 1940), reason: 'opens on the saved value');
    (wheel(BirthSheet.monthWheelKey).controller! as FixedExtentScrollController).jumpToItem(7);
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('February 2007'), findsOneWidget);
    expect(t.takeException(), isNull);
    await _drain(t);
  });

  test('birth years run from the newest adult year down to 1940; 18 counts from the birth month', () {
    final now = DateTime(2026, 6, 15);
    final years = ProfileRules.birthYears(now);
    expect((years.first, years.last), (2008, 1940));
    expect(ProfileRules.isAdult(6, 2008, now), isTrue);
    expect(ProfileRules.isAdult(7, 2008, now), isFalse);
    expect(ProfileRules.isAdult(5, 2008, now), isTrue);
  });

  testWidgets('Get Started calls createOnboardingAccount once with the phone, the trimmed name, the gender and the birth month', (t) async {
    _setup();
    await _open(t);
    await OnboardingWalk.basicName(t, '  Rahul Mehra  ', gender: 'Other');
    await _tapStart(t);
    expect(_auth.calls, hasLength(1));
    final call = _auth.calls.single;
    expect(call['phone'], _phone);
    expect(call['name'], 'Rahul Mehra');
    expect(call['gender'], 'Other');
    expect(call['birthMonth'], 1);
    expect(call['birthYear'], DateTime.now().year - 18);
    for (final k in ['interests', 'skills', 'about', 'homeCityName', 'homeStateName']) {
      expect(call[k], isNull, reason: '$k must not be sent from Fill basic details');
    }
    await _drain(t);
  });

  testWidgets('after the account is made it leaves through postLoginRoute (role select for a new account)', (t) async {
    _setup();
    await _open(t);
    await OnboardingWalk.basicName(t, 'Rahul Mehra');
    await _tapStart(t);
    await t.pumpAndSettle();
    expect(_auth.postLoginRoute, AppRoutes.roleSelect);
    expect(Get.currentRoute, AppRoutes.roleSelect);
    expect(find.text('page ${AppRoutes.roleSelect}'), findsOneWidget);
    expect(find.byType(BasicDetailsScreen), findsNothing);
    await _drain(t);
  });

  testWidgets('a failed create stays on the page', (t) async {
    _setup();
    _auth.createOk = false;
    await _open(t);
    await OnboardingWalk.basicName(t, 'Rahul Mehra');
    await _tapStart(t);
    expect(_auth.calls, hasLength(1));
    expect(find.byType(BasicDetailsScreen), findsOneWidget);
    expect(find.text(BasicDetailsStrings.button), findsOneWidget);
    await _drain(t);
  });

  testWidgets('system back before the account exists goes back to login', (t) async {
    _setup();
    await _open(t);
    await t.binding.handlePopRoute();
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 700));
    expect(find.byType(BasicDetailsScreen), findsNothing);
    expect(find.text('page ${AppRoutes.login}'), findsOneWidget);
    await _drain(t);
  });
}
