import 'dart:io';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_stay_owner.dart';
import 'package:bakhli/features/taxi/models/taxi_owner_model.dart';
import 'package:bakhli/features/taxi/models/taxi_vehicle_type_model.dart';
import 'package:bakhli/features/taxi/setup/taxi_repository.dart';
import 'package:bakhli/features/taxi/setup/taxi_setup_controller.dart';
import 'package:bakhli/features/taxi/setup/taxi_vehicle_screen.dart';
import 'package:bakhli/features/taxi/taxi_option_sets.dart';
import 'package:bakhli/features/taxi/taxi_vehicle_types_controller.dart';
import 'package:bakhli/features/taxi_driver/hub/taxi_display_photo_action.dart';
import 'package:bakhli/features/taxi_driver/strings/taxi_photo_strings.dart';
import 'package:bakhli/utils/photo_upload/photo_check.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import '../../../support/owner_fakes.dart';
import '../../../support/real_phone.dart';
import 'taxi_setup_fixtures.dart';

class _Types extends TaxiVehicleTypesController {
  @override
  // ignore: must_call_super
  void onInit() {
    types.value = const [TaxiVehicleTypeModel(id: 'v3', name: 'Maruti Ertiga', category: 'MUV', defaultSeats: 7, sortOrder: 1)];
  }

  @override
  Future<void> load() async {}
}

class _Picker extends ImagePickerPlatform {
  _Picker(this.path);
  final String path;

  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async => XFile(path);
}

// Server photo list after each call, in server order (the cover first).
class _PhotoTaxi extends SetupTaxi {
  _PhotoTaxi(super.model, {this.addLimit = false, this.uploadLimit = false}) : server = [...?model?.displayPhotos];
  bool refuse = false;
  final gone = <String>{};
  final List<TaxiPhotoItem> server;
  final bool addLimit;
  final bool uploadLimit;
  final calls = <String>[];
  var _n = 0;

  TaxiPhotoList _list({String? created}) => TaxiPhotoList(photos: List.of(server), cover: server.isEmpty ? null : server.first.url, createdId: created, createdUrl: created == null ? null : 'https://res.cloudinary.com/x/$created.jpg');

  @override
  Future<TaxiPhotoList?> deletePhoto(String photoId) async {
    calls.add('delete:$photoId');
    server.removeWhere((p) => p.id == photoId);
    return _list();
  }

  @override
  Future<TaxiPhotoList?> addPhoto(String filePath, {void Function(int, int)? onProgress}) async {
    calls.add('add');
    if (refuse) {
      lastErrorType = PhotoCheck.rejectedType;
      return null;
    }
    if (addLimit || server.length >= TaxiOptionSets.maxPhotos) {
      lastErrorType = TaxiSetupController.photoLimitType;
      return null;
    }
    final id = 'new${++_n}';
    server.add(TaxiPhotoItem(id: id, url: 'https://res.cloudinary.com/x/$id.jpg'));
    return _list(created: id);
  }

  @override
  Future<TaxiPhotoList?> replacePhoto(String photoId, String filePath, {void Function(int, int)? onProgress}) async {
    calls.add('replace:$photoId');
    lastErrorStatus = null;
    if (refuse) {
      lastErrorType = PhotoCheck.rejectedType;
      return null;
    }
    final at = server.indexWhere((p) => p.id == photoId);
    if (gone.contains(photoId) || at < 0) {
      server.removeWhere((p) => p.id == photoId);
      lastErrorStatus = 404;
      return null;
    }
    server[at] = TaxiPhotoItem(id: photoId, url: 'https://res.cloudinary.com/x/$photoId-v${++_n}.jpg');
    return TaxiPhotoList(photos: List.of(server), cover: server.first.url, createdId: photoId, createdUrl: server[at].url);
  }

  @override
  Future<TaxiPhotoList?> makeCover(String photoId) async {
    calls.add('cover:$photoId');
    final p = server.firstWhere((x) => x.id == photoId);
    server
      ..remove(p)
      ..insert(0, p);
    return _list();
  }

  @override
  Future<TaxiPhotoResult?> uploadDisplayPhoto(String filePath, {void Function(int, int)? onProgress, bool reload = true}) async {
    calls.add('upload');
    if (uploadLimit) {
      lastErrorType = TaxiSetupController.photoLimitType;
      return null;
    }
    return const TaxiPhotoResult(photoUrl: 'https://res.cloudinary.com/x/u.jpg');
  }
}

List<TaxiPhotoItem> _photos(int n) => [for (var i = 1; i <= n; i++) TaxiPhotoItem(id: 'p$i', url: 'https://res.cloudinary.com/x/p$i.jpg')];

TaxiOwnerModel _live(int n) => setupTaxi(
      status: TaxiStatus.approved,
      percent: 100,
      step1: true,
      identity: true,
      plateUrl: 'https://res.cloudinary.com/x/plate.jpg',
      displayPhotos: _photos(n),
      everApproved: true,
      platePhotoLocked: true,
    );

const _jpeg = [0xFF, 0xD8, 0xFF, 0xE0, 0, 0x10, 0x4A, 0x46, 0x49, 0x46, 0, 1];

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump(const Duration(milliseconds: 150));
  }
}

// The picked file is read and checked with real I/O, which a loaded machine finishes after the fixed settle.
Future<void> _settleUntil(WidgetTester t, bool Function() done) async {
  for (var i = 0; i < 40 && !done(); i++) {
    await _settle(t);
  }
  await _settle(t);
}

void main() {
  late Directory dir;
  late ImagePickerPlatform before;
  setUpAll(() => initTestStorage('taxi_manage_photos'));
  setUp(() {
    dir = Directory.systemTemp.createTempSync('taxi_manage');
    before = ImagePickerPlatform.instance;
    DS.applyApproved();
  });
  tearDown(() {
    DS.debugReset();
    ImagePickerPlatform.instance = before;
    tearDownTaxiSetup();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps the decoded preview file open until the image cache lets go.
    }
  });

  _PhotoTaxi install(TaxiOwnerModel model, {bool addLimit = false, bool uploadLimit = false}) {
    setUpTaxiSetup(model);
    Get.put<TaxiVehicleTypesController>(_Types());
    final c = _PhotoTaxi(model, addLimit: addLimit, uploadLimit: uploadLimit);
    Get.replace<TaxiSetupController>(c);
    return c;
  }

  Future<_PhotoTaxi> open(WidgetTester t, int n, {Size size = const Size(411, 1400), double textScale = 1.0}) async {
    final c = install(_live(n));
    await t.pumpWidget(const SizedBox.shrink());
    await pumpPhone(t, const TaxiVehicleScreen(photosOnly: true), size: size, textScale: textScale, toastHost: true);
    await _settle(t);
    return c;
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 11));
  }

  test('G9 the vehicle edit flow is unchanged and the photos page is its own one-step flow', () {
    expect(TaxiWizardStep.editFlow, [TaxiWizardStep.vehicle, TaxiWizardStep.driver, TaxiWizardStep.base]);
    expect(TaxiWizardStep.photosFlow, [TaxiWizardStep.photos]);
  });

  testWidgets('G9 manage photos opens on the photos step: 4 of 4, a Change on every tile, Save, no Skip, no step bar', (t) async {
    await open(t, 4);
    expect(find.text(TaxiPhotoStrings.photosTitle), findsOneWidget);
    expect(find.byKey(TaxiWizardKeys.photosMeter), findsOneWidget);
    expect(find.text(TaxiPhotoStrings.meter(4, 4)), findsOneWidget);
    expect(find.text(TaxiPhotoStrings.change), findsNWidgets(4));
    expect(find.byTooltip(TaxiPhotoStrings.removePhoto), findsNWidgets(4));
    expect(find.byKey(TaxiWizardKeys.photosSkip), findsNothing);
    expect(find.byKey(TaxiWizardKeys.photosAdd), findsNothing);
    expect(find.byType(FlowStepBar), findsNothing);
    expect(find.text('Save'), findsOneWidget);
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('G9 change the cover at the limit of 4: replaced in place, nothing is deleted or added', (t) async {
    ImagePickerPlatform.instance = _Picker((File('${dir.path}/new.jpg')..writeAsBytesSync(_jpeg)).path);
    final c = await open(t, 4);
    await t.tap(find.text(TaxiPhotoStrings.change).first);
    await _settle(t);
    await t.tap(find.text('Choose from Gallery'));
    await _settleUntil(t, () => find.text(TaxiPhotoStrings.meter(4, 4)).evaluate().isNotEmpty);
    expect(find.text(TaxiPhotoStrings.meter(4, 4)), findsOneWidget);
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(c.calls, ['replace:p1']);
    expect(c.server.map((p) => p.id).toList(), ['p1', 'p2', 'p3', 'p4']);
    await close(t);
  });

  Future<void> replaceFirst(WidgetTester t, int meter) async {
    await t.tap(find.text(TaxiPhotoStrings.change).first);
    await _settle(t);
    await t.tap(find.text('Choose from Gallery'));
    await _settleUntil(t, () => find.text(TaxiPhotoStrings.meter(meter, 4)).evaluate().isNotEmpty);
  }

  testWidgets('a refused replacement keeps the old photo, is marked on its tile, is not sent again and X restores', (t) async {
    ImagePickerPlatform.instance = _Picker((File('${dir.path}/bad.jpg')..writeAsBytesSync(File('assets/images/design/hotel/hotel_1.png').readAsBytesSync())).path);
    final c = await open(t, 3, size: const Size(360, 900));
    c.refuse = true;
    await replaceFirst(t, 3);
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(c.calls, ['replace:p1']);
    expect(c.server.map((p) => p.id).toList(), ['p1', 'p2', 'p3']);
    expect(find.text(PhotoCheck.rejected), findsWidgets);
    expect(find.text(TaxiPhotoStrings.uploadFailedTitle), findsNothing);
    expect(find.text(TaxiPhotoStrings.photosTitle), findsOneWidget);
    await shotsTo(t, 'taxi_rejected');
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(c.calls, ['replace:p1']);
    await t.tap(find.byTooltip(TaxiPhotoStrings.removePhoto).first);
    await _settle(t);
    expect(t.widgetList<PhotoTile3D>(find.byType(PhotoTile3D)).where((p) => p.error != null), isEmpty);
    expect(find.text(TaxiPhotoStrings.meter(3, 4)), findsOneWidget);
    await close(t);
  });

  testWidgets('a refused replacement in a full set keeps the old photo on the server and X brings it back', (t) async {
    ImagePickerPlatform.instance = _Picker((File('${dir.path}/bad4.jpg')..writeAsBytesSync(_jpeg)).path);
    final c = await open(t, 4);
    c.refuse = true;
    await replaceFirst(t, 4);
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(c.calls, ['replace:p1']);
    expect(c.server.map((p) => p.id).toList(), ['p1', 'p2', 'p3', 'p4']);
    await t.tap(find.byTooltip(TaxiPhotoStrings.removePhoto).first);
    await _settle(t);
    expect(find.text(TaxiPhotoStrings.meter(4, 4)), findsOneWidget);
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(c.calls, ['replace:p1']);
    await close(t);
  });

  testWidgets('replacing below the limit is one replace call: same id and place', (t) async {
    ImagePickerPlatform.instance = _Picker((File('${dir.path}/ok.jpg')..writeAsBytesSync(_jpeg)).path);
    final c = await open(t, 3);
    await replaceFirst(t, 3);
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(c.calls, ['replace:p1']);
    expect(c.server.map((p) => p.id).toList(), ['p1', 'p2', 'p3']);
    await close(t);
  });

  testWidgets('replacing a photo removed on another phone adds the new one instead', (t) async {
    ImagePickerPlatform.instance = _Picker((File('${dir.path}/gone.jpg')..writeAsBytesSync(_jpeg)).path);
    final c = await open(t, 3);
    c.gone.add('p1');
    await replaceFirst(t, 3);
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(c.calls, ['replace:p1', 'add', 'cover:new1']);
    expect(c.server.map((p) => p.id).toList(), ['new1', 'p2', 'p3']);
    await close(t);
  });

  testWidgets('G9 remove a photo, then add a new one in its place', (t) async {
    ImagePickerPlatform.instance = _Picker((File('${dir.path}/add.jpg')..writeAsBytesSync(_jpeg)).path);
    final c = await open(t, 4);
    await t.tap(find.byTooltip(TaxiPhotoStrings.removePhoto).at(2));
    await _settle(t);
    expect(find.text(TaxiPhotoStrings.meter(3, 4)), findsOneWidget);
    expect(find.byKey(TaxiWizardKeys.photosAdd), findsOneWidget);
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(c.calls, ['delete:p3']);
    expect(c.server.map((p) => p.id).toList(), ['p1', 'p2', 'p4']);
    await close(t);
  });

  testWidgets('G9 removing the cover makes the next photo the cover (no extra cover call when the server already moved it)', (t) async {
    final c = await open(t, 2);
    await t.tap(find.byTooltip(TaxiPhotoStrings.removePhoto).first);
    await _settle(t);
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(c.calls, ['delete:p1']);
    await close(t);
  });

  testWidgets('G9 Save with no change calls nothing', (t) async {
    final c = await open(t, 3);
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(c.calls, isEmpty);
    await close(t);
  });

  testWidgets('G9 back with an unsaved removal asks to discard', (t) async {
    await open(t, 3);
    await t.tap(find.byTooltip(TaxiPhotoStrings.removePhoto).first);
    await _settle(t);
    await t.tap(find.byKey(TaxiWizardKeys.back));
    await _settle(t);
    expect(find.text('Discard changes?'), findsOneWidget);
    await close(t);
  });

  testWidgets('G9 manage photos at 320x640 and text scale 1.3: no overflow', (t) async {
    await open(t, 4, size: const Size(320, 640), textScale: 1.3);
    expect(t.takeException(), isNull);
    expect(find.text(TaxiPhotoStrings.photosTitle), findsOneWidget);
    await close(t);
  });

  Future<void> pumpHubButton(WidgetTester t, int count) async {
    await pumpPhone(
      t,
      Scaffold(body: Builder(builder: (context) => Center(child: TextButton(onPressed: () => TaxiDisplayPhotoAction.change(context, photoCount: count), child: const Text('go'))))),
      toastHost: true,
    );
    await t.pump();
    await t.tap(find.text('go'));
    await _settle(t);
  }

  testWidgets('G9 hub Change at 4 photos shows the limit dialog with Manage photos, never Upload Failed or the picker', (t) async {
    final c = install(_live(4));
    await pumpHubButton(t, 4);
    expect(find.text(TaxiPhotoStrings.limitTitle), findsOneWidget);
    expect(find.text(TaxiPhotoStrings.limitBody(4)), findsOneWidget);
    expect(find.text(TaxiPhotoStrings.managePhotos), findsOneWidget);
    expect(find.text(TaxiPhotoStrings.uploadFailedTitle), findsNothing);
    expect(find.text('Choose from Gallery'), findsNothing);
    expect(c.calls, isEmpty);
    await close(t);
  });

  testWidgets('G9 hub Change refused by the server limit (count was stale) shows the limit dialog, not Upload Failed', (t) async {
    ImagePickerPlatform.instance = _Picker((File('${dir.path}/hub.jpg')..writeAsBytesSync(_jpeg)).path);
    final c = install(_live(3), uploadLimit: true);
    await pumpHubButton(t, 3);
    await t.tap(find.text('Choose from Gallery'));
    await _settleUntil(t, () => c.calls.isNotEmpty);
    expect(c.calls, ['upload']);
    expect(find.text(TaxiPhotoStrings.limitTitle), findsOneWidget);
    expect(find.text(TaxiPhotoStrings.uploadFailedTitle), findsNothing);
    await close(t);
  });

  testWidgets('G9 uploadDisplayPhoto: a TaxiPhotoLimit refusal is quiet (no toast) and leaves the type for the caller', (t) async {
    install(_live(4));
    await pumpPhone(t, const Scaffold(body: SizedBox.expand()), toastHost: true);
    final c = TaxiSetupController(repo: const _LimitRepo());
    TaxiPhotoResult? r;
    await t.runAsync(() async => r = await c.uploadDisplayPhoto('/x.jpg', reload: false));
    await t.pump(const Duration(milliseconds: 300));
    expect(r, isNull);
    expect(c.lastErrorType, TaxiSetupController.photoLimitType);
    expect(find.text('You can add up to 4 taxi photos.'), findsNothing);
    expect(c.displayUploading.value, isFalse);
    await close(t);
  });
}

Future<void> shotsTo(WidgetTester t, String name) async {
  shotsDir = 'build/photo_screens';
  await shot(t, name);
}

class _LimitRepo extends TaxiRepository {
  const _LimitRepo();

  @override
  Future<TaxiPhotoList> addPhoto(String filePath, {void Function(int, int)? onProgress}) async {
    final req = RequestOptions(path: '/taxis/me/photos');
    throw DioException(
      requestOptions: req,
      type: DioExceptionType.badResponse,
      response: Response(requestOptions: req, statusCode: 409, data: {
        'success': false,
        'message': 'You can add up to 4 taxi photos.',
        'error': {'type': 'TaxiPhotoLimit'},
      }),
    );
  }
}
