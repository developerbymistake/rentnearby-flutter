import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/tone_segment_control.dart';
import 'package:bakhli/features/owner_core/strings/owner_shared_strings.dart';
import 'package:bakhli/features/owner_core/ui/owner_ui.dart';
import 'package:bakhli/features/stay_owner/quotation/pdf/quote_engine.dart';
import 'package:bakhli/features/stay_owner/quotation/data/quote_models.dart';
import 'package:bakhli/features/stay_owner/quotation/model/quote_draft.dart';
import 'package:bakhli/features/stay_owner/quotation/model/quote_prefill.dart';
import 'package:bakhli/features/stay_owner/quotation/screens/quote_preview_screen.dart';
import 'package:bakhli/features/stay_owner/quotation/controllers/quote_form_controller.dart';
import 'package:bakhli/features/stay_owner/quotation/data/quote_doc_store.dart';
import 'package:bakhli/features/stay_owner/quotation/screens/quote_form_screen.dart';
import 'package:bakhli/features/stay_owner/strings/stay_quote_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:toastification/toastification.dart';

import '../../../../support/page_keyboard_probe.dart';
import 'quote_fakes.dart';

void main() {
  late FakeEngine engine;
  late FakeSource source;
  late QuoteDocStore store;
  final realOpen = QuoteFormController.openStore;

  setUp(() {
    DS.applyApproved();
    store = memoryStore(timers: TimerLog(), now: () => DateTime(2026, 11, 27));
    QuoteFormController.openStore = (_) async => store;
  });

  tearDown(() {
    QuoteFormController.openStore = realOpen;
    DS.debugReset();
    Get.reset();
  });

  Future<void> pump(WidgetTester t, {String gstin = '', Size? size, double scale = 1.0}) async {
    engine = FakeEngine();
    source = FakeSource(business0: sampleBusiness(gstin: gstin));
    if (size == null) {
      await t.binding.setSurfaceSize(const Size(420, 3200));
      addTearDown(() => t.binding.setSurfaceSize(null));
    } else {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
    }
    await t.pumpWidget(GetMaterialApp(
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
      home: QuoteFormScreen(args: const {'new': true}, source: source, engine: engine),
      getPages: [
        GetPage<dynamic>(
          name: AppRoutes.stayQuotationBusiness,
          page: () => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  source.business0 = sampleBusiness();
                  Get.back<dynamic>(result: true);
                },
                child: const Text('save business'),
              ),
            ),
          ),
        ),
      ],
    ));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> openRow(WidgetTester t, String title) async {
    await t.ensureVisible(find.text(title));
    await t.pumpAndSettle();
    await t.tap(find.text(title));
    await t.pumpAndSettle();
  }

  Finder inField(String label) => find.descendant(of: find.byWidgetPredicate((w) => w is PillField && w.label == label), matching: find.byType(EditableText));

  testWidgets('keyboard per frame (320x568 @1.3): header fixed, the total bar rides the keyboard, caret visible', (t) async {
    await pump(t, size: pageProbeSize, scale: pageProbeTextScale);
    final field = find.byType(TextField).first;
    await t.ensureVisible(field);
    await t.pump();
    final cta = find.ancestor(of: find.text(StayQuoteStrings.preview), matching: find.byType(PrimaryButton));
    await probePageKeyboardFrames(t, header: find.byKey(OwnerPlainFrame.backKey), cta: cta, field: field);
  });

  testWidgets('Q7 the document type comes first; Valid till defaults to the date + 7 days', (t) async {
    await pump(t);
    expect(t.getTopLeft(find.byType(ToneSegmentControl)).dy, lessThan(t.getTopLeft(find.text(StayQuoteStrings.guest)).dy));
    final now = DateTime.now();
    final valid = DateTime(now.year, now.month, now.day).add(const Duration(days: 7));
    expect(find.text(StayQuoteStrings.dateValue(DateTime(now.year, now.month, now.day), valid)), findsOneWidget);
    await openRow(t, StayQuoteStrings.dateAndValidity);
    expect(find.text(StayQuoteStrings.dayMonth(valid)), findsOneWidget);
    expect(engine.calls, contains('warmUp'));
  });

  testWidgets('New quotation from Home: blank form, no enquiry asked, guest typed by hand', (t) async {
    await pump(t);
    expect(find.text(StayQuoteStrings.newQuotation), findsOneWidget);
    expect(find.text(StayQuoteStrings.chooseEnquiry), findsNothing);
    final name = find.descendant(of: find.byWidgetPredicate((w) => w is PillField && w.label == StayQuoteStrings.guestName), matching: find.byType(EditableText));
    expect(t.widget<EditableText>(name).controller.text, isEmpty);
    await t.enterText(name, 'Walk-in guest');
    await t.pump();
    expect(find.text('Walk-in guest'), findsWidgets);
  });

  testWidgets('Q9 / I5 no GSTIN: hint line; after Business details saves a GSTIN the GST field shows at once', (t) async {
    await pump(t);
    await openRow(t, StayQuoteStrings.discountAndGst);
    expect(find.text(StayQuoteStrings.gst), findsNothing);
    await t.ensureVisible(find.text(StayQuoteStrings.gstHint));
    await t.tap(find.text(StayQuoteStrings.gstHint));
    await t.pumpAndSettle();
    await t.tap(find.text('save business'));
    await t.pumpAndSettle();
    expect(find.text(StayQuoteStrings.gstHint), findsNothing);
    expect(find.text(StayQuoteStrings.gst), findsOneWidget);
  });

  testWidgets('I5 a hub change while the form is open (logo, terms, GSTIN) reaches the form', (t) async {
    await pump(t);
    await openRow(t, StayQuoteStrings.discountAndGst);
    expect(find.text(StayQuoteStrings.gst), findsNothing);
    source.changeBusiness(sampleBusiness());
    await t.pump();
    await t.pump();
    expect(find.text(StayQuoteStrings.gst), findsOneWidget);
  });

  testWidgets('m4 quick-add and mock copy: chips read "+ Room", meal pills carry their sub lines', (t) async {
    await pump(t);
    expect(find.text(StayQuoteStrings.quickRoomChip), findsOneWidget);
    expect(find.text(StayQuoteStrings.quickExtraChip), findsOneWidget);
    expect(find.text(StayQuoteStrings.mealEpSub), findsNothing);
    await openRow(t, StayQuoteStrings.guestsAndMeal);
    expect(find.text(StayQuoteStrings.mealEpSub), findsOneWidget);
    expect(find.text(StayQuoteStrings.mealApSub), findsOneWidget);
    await t.tap(find.text(StayQuoteStrings.mealCp));
    await t.pump();
    expect(QuoteFormController.maybe!.draft.value.meal, QuoteMeal.cp);
    await t.tap(find.text(StayQuoteStrings.mealCp));
    await t.pump();
    expect(QuoteFormController.maybe!.draft.value.meal, QuoteMeal.none);
  });

  testWidgets('the form registers its controller and removes it when the page goes (the next document starts clean)', (t) async {
    await pump(t);
    expect(QuoteFormController.maybe, isNotNull);
    final first = QuoteFormController.maybe!.draft.value.documentId;
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    expect(QuoteFormController.maybe, isNull);
    await pump(t);
    expect(QuoteFormController.maybe!.draft.value.documentId, isNot(first));
  });

  testWidgets('optional parts are closed rows with their value; a tap opens, the next closes; typed text stays', (t) async {
    await pump(t);
    for (final title in [StayQuoteStrings.phoneAndBooked, StayQuoteStrings.guestsAndMeal, StayQuoteStrings.discountAndGst, StayQuoteStrings.noteForGuest, StayQuoteStrings.termsTitle, StayQuoteStrings.dateAndValidity]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(find.text(StayQuoteStrings.none), findsOneWidget);
    expect(find.text(StayQuoteStrings.mySavedText), findsOneWidget);
    expect(find.text(StayQuoteStrings.guestsValue(1, 0, 0, null)), findsOneWidget);
    expect(find.text(StayQuoteStrings.phone), findsNothing);
    expect(find.text(StayQuoteStrings.paymentsReceived), findsNothing);

    await openRow(t, StayQuoteStrings.phoneAndBooked);
    await t.enterText(inField(StayQuoteStrings.phone), '98111');
    await t.pump();
    await openRow(t, StayQuoteStrings.phoneAndBooked);
    expect(inField(StayQuoteStrings.phone), findsNothing);
    expect(find.text('98111'), findsOneWidget);
    await openRow(t, StayQuoteStrings.phoneAndBooked);
    expect(t.widget<EditableText>(inField(StayQuoteStrings.phone)).controller.text, '98111');

    await openRow(t, StayQuoteStrings.termsTitle);
    await t.ensureVisible(find.text(StayQuoteStrings.useSavedCancellation));
    await t.tap(find.text(StayQuoteStrings.useSavedCancellation));
    await t.pumpAndSettle();
    expect(find.text(StayQuoteStrings.changedForDoc), findsOneWidget);
    expect(t.widget<EditableText>(inField(StayQuoteStrings.cancellationForDoc)).controller.text, sampleBusiness().cancellationText);
  });

  testWidgets('a failed check opens the rows with errors, scrolls to the first one and opens no preview', (t) async {
    await pump(t, size: const Size(360, 640));
    final c = QuoteFormController.maybe!;
    c.setGuestName('Asha');
    c.addLine(description: 'Room', rate: 100, qty: 1, nights: 1);
    c.setDiscount(5000);
    await t.pump();
    expect(find.text(StayQuoteStrings.errDiscount), findsNothing);
    await t.tap(find.widgetWithText(PrimaryButton, StayQuoteStrings.preview));
    await t.pumpAndSettle();
    expect(find.text(StayQuoteStrings.errDiscount), findsOneWidget);
    expect(t.getTopLeft(find.text(StayQuoteStrings.discountAndGst)).dy, inInclusiveRange(0, 640));
    expect(find.text(StayQuoteStrings.fixForm), findsWidgets);
    Toastification().dismissAll(delayForAnimation: false);
    await t.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('an empty form marks the guest name and the items and scrolls to the guest', (t) async {
    await pump(t, size: const Size(360, 640));
    await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -900));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(PrimaryButton, StayQuoteStrings.preview));
    await t.pumpAndSettle();
    expect(find.text(StayQuoteStrings.errGuest), findsOneWidget);
    expect(find.text(StayQuoteStrings.errLines), findsOneWidget);
    expect(t.getTopLeft(find.text(StayQuoteStrings.guest)).dy, inInclusiveRange(0, 400));
    Toastification().dismissAll(delayForAnimation: false);
    await t.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('a payment chip adds nothing until Save', (t) async {
    await pump(t);
    final c = QuoteFormController.maybe!;
    c.setKind(QuoteKind.proforma);
    await t.pumpAndSettle();
    await openRow(t, StayQuoteStrings.paymentsReceived);

    await t.ensureVisible(find.text(StayQuoteStrings.payCash));
    await t.tap(find.text(StayQuoteStrings.payCash));
    await t.pumpAndSettle();
    expect(find.text(StayQuoteStrings.payment), findsOneWidget);
    expect(c.draft.value.payments, isEmpty);
    Navigator.of(t.element(find.text(StayQuoteStrings.payment))).pop();
    await t.pumpAndSettle();
    expect(c.draft.value.payments, isEmpty);

    await t.tap(find.text(StayQuoteStrings.payCash));
    await t.pumpAndSettle();
    await t.enterText(inField(StayQuoteStrings.amount), '500');
    await t.tap(find.widgetWithText(PrimaryButton, StayQuoteStrings.save));
    await t.pumpAndSettle();
    expect(c.draft.value.payments.single.amount, 500);
    expect(c.draft.value.payments.single.label, StayQuoteStrings.payCashLabel);
  });

  testWidgets('real routes: Preview and Edit keep the form; a new document and an enquiry never reopen the old one', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 3200));
    addTearDown(() => t.binding.setSurfaceSize(null));
    engine = FakeEngine()..previewPages = [FakeEngine.tinyPage()];
    source = FakeSource(business0: sampleBusiness());
    Map<String, dynamic> args() => Map<String, dynamic>.from(Get.arguments as Map);
    await t.pumpWidget(GetMaterialApp(
      home: const Scaffold(body: Text('home')),
      getPages: [
        GetPage<dynamic>(name: AppRoutes.stayQuotationEdit, page: () => QuoteFormScreen(args: args(), source: source, engine: engine)),
        GetPage<dynamic>(name: AppRoutes.stayQuotationPreview, page: () => QuotePreviewScreen(args: args(), source: source, engine: engine, offline: () async => false)),
      ],
    ));
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    String name() => t.widget<EditableText>(inField(StayQuoteStrings.guestName)).controller.text;

    Get.toNamed<dynamic>(AppRoutes.stayQuotationEdit, arguments: const {'new': true});
    await settle();
    await t.enterText(inField(StayQuoteStrings.guestName), 'Asha');
    final c = QuoteFormController.maybe!;
    c.addLine(description: 'Room', rate: 100, qty: 1, nights: 1);
    final first = c.draft.value.documentId;
    await t.pump();
    await t.tap(find.widgetWithText(PrimaryButton, StayQuoteStrings.preview));
    await settle();
    expect(find.text(StayQuoteStrings.downloadPdf), findsOneWidget);
    await t.tap(find.text(StayQuoteStrings.modern));
    await settle();
    await t.tap(find.text(StayQuoteStrings.edit));
    await settle();
    expect(find.text(StayQuoteStrings.downloadPdf), findsNothing);
    expect(name(), 'Asha');
    expect(identical(QuoteFormController.maybe, c), isTrue);
    expect(c.draft.value.template, 'modern');

    Get.back<dynamic>();
    await settle();
    expect(QuoteFormController.maybe, isNull);
    Get.toNamed<dynamic>(AppRoutes.stayQuotationEdit, arguments: const {'new': true});
    await settle();
    expect(name(), isEmpty);
    expect(QuoteFormController.maybe!.draft.value.documentId, isNot(first));
    Get.back<dynamic>();
    await settle();

    Get.toNamed<dynamic>(AppRoutes.stayQuotationEdit, arguments: {'prefill': const QuotePrefill(enquiryId: 'e1', guestName: 'Rohit').toArgs()});
    await settle();
    expect(name(), 'Rohit');
    expect(QuoteFormController.maybe!.draft.value.enquiryId, 'e1');
  });

  testWidgets('a failed open says so with the error code, not the offline line', (t) async {
    engine = FakeEngine();
    source = FakeSource(business0: sampleBusiness())..bankError = const QuoteEngineException(QuoteEngineFailure.renderFailed, 'x', 'storageDir/timeout');
    await t.pumpWidget(GetMaterialApp(
      home: const Scaffold(body: Text('home')),
      getPages: [GetPage<dynamic>(name: AppRoutes.stayQuotationEdit, page: () => QuoteFormScreen(args: const {'new': true}, source: source, engine: engine))],
    ));
    Get.toNamed<dynamic>(AppRoutes.stayQuotationEdit);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining(StayQuoteStrings.errorCode('storageDir/timeout')), findsOneWidget);
    expect(find.textContaining(OwnerSharedStrings.somethingWrong), findsOneWidget);
    expect(find.text(StayQuoteStrings.firstOpenOffline), findsNothing);
    expect(find.text('home'), findsOneWidget);
    Toastification().dismissAll(delayForAnimation: false);
    await t.pumpAndSettle(const Duration(seconds: 5));
  });
}
