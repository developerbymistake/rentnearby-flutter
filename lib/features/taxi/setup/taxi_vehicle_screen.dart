import 'dart:io';
import '../../map_howto/pin_howto.dart';
import '../../outings/create/create_strings.dart';
import 'dart:math' as math;
import 'package:animations/animations.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;
import 'package:permission_handler/permission_handler.dart';
import '../../../config/app_routes.dart';
import '../../../config/app_tabs.dart';
import '../../../controllers/auth_controller.dart';
import '../../../design/design.dart';
import '../../../design/extra/ext_stay_owner.dart';
import '../../../design/extra/ext_taxi_owner.dart';
import '../../../design/extra/taxi_setup_kit.dart';
import '../../../models/city_model.dart';
import '../../../screens/add_listing_location_mixin.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/photo_upload/photo_check.dart';
import '../../../widgets/photo_wait.dart';
import '../../../utils/money_format.dart';
import '../../../widgets/onboarding_closed_dialog.dart';
import '../../../widgets/photo_permission_dialog.dart';
import '../../owner_core/onboarding/onboarding_exit.dart';
import '../../owner_core/onboarding/owner_city_search.dart';
import '../../taxi_driver/strings/taxi_gate_strings.dart';
import '../models/taxi_owner_model.dart';
import '../taxi_option_sets.dart';
import '../taxi_status_sync.dart';
import '../../taxi_driver/hub/taxi_hub_sheets.dart';
import '../taxi_vehicle_types_controller.dart';
import 'taxi_identity_validators.dart';
import 'taxi_onboarding_look.dart';
import 'taxi_photo_pick.dart';
import 'taxi_rate_form.dart';
import 'taxi_review_strings.dart';
import 'taxi_routes_form.dart';
import 'taxi_setup_controller.dart';
import 'taxi_setup_dialog.dart';
import 'taxi_vehicle_type_picker_sheet.dart';
import '../../taxi_driver/strings/taxi_photo_strings.dart';
import '../../taxi_driver/strings/taxi_setup_strings.dart';
import '../../taxi_driver/taxi_driver_deps.dart';

abstract final class TaxiPlateDecode {
  static int width(double width, double dpr) => (width * dpr).round().clamp(1, KitPhoto.maxDecodePx);

  // Plate, plate photo, licence or date of birth on a once-approved taxi go back to review.
  static bool needsReview({required String plate, required String initialPlate, required bool newPhoto, required bool licenceTyped, required bool dobPicked}) =>
      TaxiOptionSets.normalizePlate(plate) != initialPlate || newPhoto || licenceTyped || dobPicked;
}

/// Wizard steps (mock TD2..TD7). Onboarding walks all seven; the vehicle edit page walks vehicle, driver and base.
abstract final class TaxiWizardStep {
  static const vehicle = 0;
  static const photos = 1;
  static const driver = 2;
  static const base = 3;
  static const route = 4;
  static const rate = 5;
  static const review = 6;
  static const onboardingFlow = [vehicle, photos, driver, base, route, rate, review];
  static const editFlow = [vehicle, driver, base];
  // Hub "Manage" after onboarding: remove, replace and add taxi photos (the cover is the first one).
  static const photosFlow = [photos];
}

/// Keys for widget tests and goldens.
abstract final class TaxiWizardKeys {
  static const photosSkip = ValueKey('taxi_photos_skip');
  static const photosDrop = ValueKey('taxi_photos_drop');
  static const photosAdd = ValueKey('taxi_photos_add');
  static const photosMeter = ValueKey('taxi_photos_meter');
  static ValueKey<String> photoChange(int i) => ValueKey('taxi_photo_change_$i');
  static const baseCard = ValueKey('taxi_base_card');
  static const basePlace = ValueKey('taxi_base_place');
  static const menu = OnbHeader.menuKey;
  static const plateField = ValueKey('taxi_plate_field');
  static const plateBlock = ValueKey('taxi_plate_photo_block');
  static const back = OnbHeader.backKey;
  static ValueKey<String> reviewRow(int step) => ValueKey('taxi_review_$step');
}

class _TaxiPhoto {
  _TaxiPhoto.remote(TaxiPhotoItem this.remote) : local = null;
  _TaxiPhoto.local(File this.local, {this.replaces}) : remote = null;

  /// The saved photo this pick takes the place of.
  TaxiPhotoItem? replaces;

  /// The server's photo check refused [local]: it is never sent again.
  bool refused = false;
  final TaxiPhotoItem? remote;
  final File? local;
  String get key => remote?.id ?? local!.path;
}

class TaxiVehicleScreen extends StatefulWidget {
  const TaxiVehicleScreen({super.key, this.onboarding = false, this.photosOnly = false});
  final bool onboarding;
  final bool photosOnly;
  static const managePhotosArg = 'taxi_manage_photos';
  @override
  State<TaxiVehicleScreen> createState() => _TaxiVehicleScreenState();
}

enum _Ring { type, seats, plate, photo, phone, whatsApp, base }

class _TaxiVehicleScreenState extends State<TaxiVehicleScreen> with AddListingLocationMixin<TaxiVehicleScreen> {
  static final ListingTone _tone = ListingTone.indigo;
  static const _vehicle = TaxiWizardStep.vehicle;
  static const _photosStep = TaxiWizardStep.photos;
  static const _driver = TaxiWizardStep.driver;
  static const _base = TaxiWizardStep.base;
  static const _route = TaxiWizardStep.route;
  static const _rateStep = TaxiWizardStep.rate;
  static const _reviewStep = TaxiWizardStep.review;

  final _ctrl = TaxiSetupController.ensure();
  final _types = TaxiVehicleTypesController.ensure();
  final _plateCtrl = TextEditingController();
  final _plateFocus = FocusNode();
  final _phoneCtrl = TextEditingController();
  final _phoneFocus = FocusNode();
  final _whatsAppCtrl = TextEditingController();
  final _whatsAppFocus = FocusNode();
  final _dlCtrl = TextEditingController();
  final _dlFocus = FocusNode();
  final _cardKeys = {for (final r in _Ring.values) r: GlobalKey()};
  final _dlKey = GlobalKey();
  final _scroll = ScrollController();
  final _routes = TaxiRoutesFormController(onboarding: true);
  final _rate = TaxiRateFormController();
  String? _savedRoutesKey;
  bool _submitting = false;
  bool _backToReview = false;
  String? _editSnapshot;

  String? _vehicleTypeId;
  String? _vehicleTypeName;
  int? _seats;
  String? _remotePhotoUrl;
  File? _localPhoto;
  final List<_TaxiPhoto> _photos = [];
  final Set<String> _removedPhotoIds = {};
  String _initPhotosKey = '';
  String? _pickedPlace;
  bool _same = true;
  int _step = TaxiWizardStep.vehicle;
  int _prevStep = TaxiWizardStep.vehicle;
  bool _isUploading = false;
  bool _isFinalizing = false;
  bool _busy = false;
  LatLng? _resolvedPin;
  String? _savedBasicKey;
  String? _uploadedStatus;
  DateTime? _dob;
  bool _showRequired = false;
  String? _serverDlError;
  String? _serverDobError;
  _Ring? _ring;

  String? _initTypeId;
  int? _initSeats;
  String _initPlate = '';
  String? _initPhotoUrl;
  String _initPhone = '';
  String _initWhatsApp = '';
  LatLng? _initPin;

  static final _locationStyle = LocationStepStyle(
    circleColorHex: DesignHex.of(ListingTone.indigo.g2),
    userDotColorHex: TaxiSetupKit.hexUser,
    accentColor: ListingPalette.indigo.text,
    addressSpinnerColor: ListingPalette.indigo.text,
    addressPrefixIcon: Icons.local_taxi_rounded,
    pinStepTitle: 'Pin Your Base *',
    pinHintNoun: 'taxi',
  );

  List<int> get _flow => widget.onboarding
      ? TaxiWizardStep.onboardingFlow
      : widget.photosOnly
          ? TaxiWizardStep.photosFlow
          : TaxiWizardStep.editFlow;
  int get _pos => _flow.indexOf(_step).clamp(0, _flow.length - 1);
  int get _nextOf => _flow[(_pos + 1).clamp(0, _flow.length - 1)];

  @override
  void initState() {
    super.initState();
    initLocationTracking(
      style: _locationStyle,
      onLocationStale: _handleLocationStale,
      onOnboardingClosed: _onResolveOnboardingClosed,
      onboardingGrandfathered: _onboardingGrandfathered,
    );
    _types.ensureLoaded();
    final t = _ctrl.taxi.value;
    _wasApproved = t?.isApproved ?? false;
    final loginPhone = TaxiOptionSets.tenDigits(Get.find<AuthController>().user.value?.phoneNumber ?? '');
    if (t != null) {
      _vehicleTypeId = t.vehicleTypeId;
      _vehicleTypeName = t.vehicleTypeName;
      _seats = t.seats;
      _plateCtrl.text = t.plateDisplay ?? t.numberPlate ?? '';
      _remotePhotoUrl = t.platePhotoUrl;
      final phone = t.contactPhone ?? '';
      _phoneCtrl.text = phone.isNotEmpty ? phone : loginPhone;
      final wa = t.whatsAppNumber ?? '';
      _same = wa.isEmpty || wa == _phone;
      if (!_same) _whatsAppCtrl.text = wa;
      final lat = t.latitude, lng = t.longitude;
      if (lat != null && lng != null) {
        _initPin = LatLng(lat, lng);
        prefillLocation(_initPin!, null);
      }
    } else {
      _phoneCtrl.text = loginPhone;
    }
    _seedPhotos(t);
    _initTypeId = _vehicleTypeId;
    _initSeats = _seats;
    _initPlate = TaxiOptionSets.normalizePlate(_plateCtrl.text);
    _initPhotoUrl = _remotePhotoUrl;
    _initPhone = _phoneCtrl.text;
    _initWhatsApp = _effectiveWhatsApp;
    if (widget.onboarding) {
      _routes.seed(t);
      _rate.seed(t);
      if (t != null && t.routesDone) _savedRoutesKey = TaxiRoutesFormController.keyOf(t.routes);
      _step = _startStep(t);
      _prevStep = _step;
    } else if (widget.photosOnly) {
      _step = _photosStep;
      _prevStep = _step;
    }
  }

  static int _startStep(TaxiOwnerModel? t) {
    if (t == null || t.isRejected || !t.step1Done || !t.identityDone) return TaxiWizardStep.vehicle;
    return t.routesDone ? TaxiWizardStep.rate : TaxiWizardStep.route;
  }

  @override
  void dispose() {
    disposeLocationTracking();
    _plateCtrl.dispose();
    _plateFocus.dispose();
    _phoneCtrl.dispose();
    _phoneFocus.dispose();
    _whatsAppCtrl.dispose();
    _whatsAppFocus.dispose();
    _dlCtrl.dispose();
    _dlFocus.dispose();
    _routes.dispose();
    _rate.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String get _phone => _phoneCtrl.text.trim();
  String get _effectiveWhatsApp => _same ? _phone : _whatsAppCtrl.text.trim();
  bool get _hasPhoto => _localPhoto != null || (_remotePhotoUrl != null && _remotePhotoUrl!.isNotEmpty);
  bool get _hasSavedDl => _ctrl.taxi.value?.hasDrivingLicence ?? false;
  bool get _hasSavedDob => _ctrl.taxi.value?.hasDateOfBirth ?? false;
  String get _dlTyped => TaxiIdentityValidators.normalizeDl(_dlCtrl.text);

  String get _photosKey => [for (final p in _photos) p.key, '-', ...(_removedPhotoIds.toList()..sort())].join(',');
  bool get _photosDirty => _photosKey != _initPhotosKey;

  void _seedPhotos(TaxiOwnerModel? t) {
    _photos
      ..clear()
      ..addAll([for (final p in t?.displayPhotos ?? const <TaxiPhotoItem>[]) _TaxiPhoto.remote(p)]);
    _removedPhotoIds.clear();
    _initPhotosKey = _photosKey;
  }

  String? get _dlError {
    final dl = _dlTyped;
    if (dl.isEmpty) {
      if (_showRequired && !_hasSavedDl) return TaxiIdentityValidators.dlRequiredMessage;
      return _serverDlError;
    }
    if (!TaxiIdentityValidators.isValidDl(dl)) return TaxiIdentityValidators.dlInvalidMessage;
    final dob = _dob;
    if (dob != null && !TaxiIdentityValidators.dlYearMatchesDob(TaxiIdentityValidators.dlIssueYear(dl), dob)) {
      return TaxiIdentityValidators.dlYearMessage;
    }
    return _serverDlError;
  }

  String? get _dobError {
    final dob = _dob;
    if (dob == null) {
      if (_showRequired && !_hasSavedDob) return TaxiIdentityValidators.dobRequiredMessage;
      return _serverDobError;
    }
    final status = TaxiIdentityValidators.dobStatus(dob, TaxiIdentityValidators.todayIst());
    return status == DobStatus.ok ? _serverDobError : TaxiIdentityValidators.dobMessage(status);
  }

  bool get _isApproved => _ctrl.taxi.value?.isApproved ?? false;
  bool get _proofLocked => _ctrl.taxi.value?.proofLocked ?? false;
  bool get _proofFrozen => _ctrl.taxi.value?.proofFrozen ?? false;
  late final bool _wasApproved;

  bool get _hasChanges {
    if (_vehicleTypeId != _initTypeId || _seats != _initSeats) return true;
    if (TaxiOptionSets.normalizePlate(_plateCtrl.text) != _initPlate) return true;
    if (_localPhoto != null || _remotePhotoUrl != _initPhotoUrl) return true;
    if (_photosDirty) return true;
    if (_phone != _initPhone || _effectiveWhatsApp != _initWhatsApp) return true;
    if (_dlTyped.isNotEmpty || _dob != null) return true;
    final pin = selectedLocation, init = _initPin;
    if (init == null) return _step == _base;
    return pin != null &&
        ((pin.latitude - init.latitude).abs() > 1e-6 || (pin.longitude - init.longitude).abs() > 1e-6);
  }

  bool get _needsReview => TaxiPlateDecode.needsReview(
        plate: _plateCtrl.text,
        initialPlate: _initPlate,
        newPhoto: _localPhoto != null,
        licenceTyped: _dlTyped.isNotEmpty,
        dobPicked: _dob != null,
      );

  bool get _blocked => _isUploading || _isFinalizing || _busy || _ctrl.isSaving.value;

  void _mark(_Ring r) {
    setState(() => _ring = r);
    _reveal(_cardKeys[r]!);
  }

  void _reveal(GlobalKey key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = key.currentContext;
      if (ctx != null && mounted) Scrollable.ensureVisible(ctx, alignment: 0.1, duration: const Duration(milliseconds: 250));
    });
  }

  void _unmark(_Ring r) {
    if (_ring == r) _ring = null;
  }

  void _handleLocationStale() {
    if (!mounted || _step != _base) return;
    _resolvedPin = null;
    AppToast.info('Your location may have changed — please recheck your pin.');
  }

  bool _onboardingGrandfathered(DistrictModel d) {
    final t = _ctrl.taxi.value;
    return t != null && t.everApproved && t.districtId == d.id;
  }

  // Keeps _resolvedPin: clearing it makes build() re-resolve the same pin and reopen this dialog.
  void _showOnboardingClosed() {
    if (!mounted) return;
    final t = _ctrl.taxi.value;
    final canCorrect = (t == null || t.isDraft) && OnboardingExit.canCorrectRole;
    OnboardingClosedDialog.show(context, onChangeRole: canCorrect ? () => OnboardingExit.openRoleCorrection(hasDraft: t != null) : null);
  }

  void _onResolveOnboardingClosed() {
    if (_step != _base) return;
    _showOnboardingClosed();
  }

  void _scheduleBaseResolve() {
    if (_step != _base || isResolvingDistrict) return;
    final pin = pinnedOrLiveLocation;
    if (pin == null) return;
    final last = _resolvedPin;
    if (last != null &&
        TaxiOptionSets.distanceMeters(last.latitude, last.longitude, pin.latitude, pin.longitude) < 20) {
      return;
    }
    _resolvedPin = pin;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _step != _base) return;
      snapLocationToUserIfUnset();
      resolveAddressIfNeeded();
    });
  }

  bool get _gatedFirst => widget.onboarding && _step == _vehicle && !_ctrl.mainBelow && !_backToReview;

  void _onBack() {
    if (_blocked) return;
    if (_pos > 0 || (widget.onboarding && _backToReview)) {
      _back();
      return;
    }
    if (widget.onboarding && !_ctrl.mainBelow) {
      final t = _ctrl.taxi.value;
      OnboardingExit.onBackFromFirstPage(isDraft: t == null || t.isDraft, hasDraft: t != null);
      return;
    }
    final pin = pinnedOrLiveLocation;
    final basicSaved = widget.onboarding &&
        _localPhoto == null &&
        !_photosDirty &&
        pin != null &&
        _savedBasicKey == _basicBody(pin).toString();
    if ((_hasChanges && !basicSaved) || (widget.onboarding && (_routes.dirty || _rate.dirty))) {
      _confirmDiscard();
    } else {
      Get.back();
    }
  }

  void _openMenu() {
    final t = _ctrl.taxi.value;
    OnboardingExit.openMenu(context, isDraft: t == null || t.isDraft, hasDraft: t != null);
  }

  Future<void> _confirmDiscard() async {
    final ok = await showTaxiSetupDialog(
      context,
      title: 'Discard changes?',
      body: 'Unsaved changes will be lost.',
      cancelLabel: 'Keep Editing',
      confirmLabel: 'Discard',
      destructive: true,
    );
    if (ok == true) Get.back();
  }

  Future<void> _showPermissionDeniedDialog(String type) async {
    final ok = await showPhotoPermissionDialog(
      context,
      title: '$type Permission Required',
      body: 'Please enable $type access in your device Settings to add photos.',
      cancelLabel: 'Cancel',
      confirmLabel: 'Open Settings',
    );
    if (ok == true) openAppSettings();
  }

  Future<void> _pickPhoto() async {
    if (_proofFrozen) return;
    final file = await TaxiPhotoPick.pick(context, onDenied: _showPermissionDeniedDialog);
    if (file == null || !mounted) return;
    final bad = await TaxiPhotoPick.reject(file);
    if (!mounted) return;
    if (bad != null) {
      AppToast.error(bad);
      return;
    }
    setState(() {
      _localPhoto = file;
      _unmark(_Ring.photo);
    });
  }

  void _removePhoto() => setState(() {
        if (_localPhoto != null) {
          _localPhoto = null;
        } else {
          _remotePhotoUrl = null;
        }
      });

  Future<void> _addTaxiPhotos() async {
    if (_blocked) return;
    const max = TaxiOptionSets.maxPhotos;
    final remaining = max - _photos.length;
    if (remaining <= 0) {
      AppToast.info(TaxiPhotoStrings.upTo(max));
      return;
    }
    final picked = await TaxiPhotoPick.pickMany(context, remaining: remaining, tone: _tone, onDenied: _showPermissionDeniedDialog);
    if (picked.isEmpty || !mounted) return;
    final ok = <File>[];
    for (final f in picked.take(remaining)) {
      final bad = await TaxiPhotoPick.reject(f);
      if (bad != null) {
        AppToast.error(bad);
        continue;
      }
      ok.add(f);
    }
    if (!mounted) return;
    setState(() => _photos.addAll([for (final f in ok) _TaxiPhoto.local(f)]));
    if (picked.length > remaining) AppToast.warning(TaxiPhotoStrings.onlyMore(remaining));
  }

  // Replace keeps the slot. The old photo stays on the server until the new one is accepted, except in a full set of 4,
  // where it has to go first.
  Future<void> _replaceTaxiPhoto(int i) async {
    if (_blocked || i >= _photos.length) return;
    final file = await TaxiPhotoPick.pick(context, onDenied: _showPermissionDeniedDialog);
    if (file == null || !mounted) return;
    final bad = await TaxiPhotoPick.reject(file);
    if (!mounted || i >= _photos.length) return;
    if (bad != null) {
      AppToast.error(bad);
      return;
    }
    final old = _photos[i].remote ?? _photos[i].replaces;
    setState(() => _photos[i] = _TaxiPhoto.local(file, replaces: old));
  }

  Future<void> _savePhotos() async {
    if (_blocked) return;
    if (!_photosDirty) {
      Get.back();
      return;
    }
    _busy = true;
    try {
      if (!await _syncPhotos()) return;
      setState(() => _isFinalizing = true);
      await _ctrl.load();
      if (!mounted) return;
      _seedPhotos(_ctrl.taxi.value);
      setState(() => _isFinalizing = false);
      TaxiStatusSync.refreshLists();
      TaxiDriverDeps.refreshHome().ignore();
      Get.back();
      AppToast.success(TaxiPhotoStrings.photosSaved);
    } finally {
      _busy = false;
      if (mounted && (_isUploading || _isFinalizing)) {
        setState(() {
          _isUploading = false;
          _isFinalizing = false;
        });
      }
    }
  }

  void _removeTaxiPhoto(int i) {
    if (_blocked || i >= _photos.length) return;
    final p = _photos[i];
    final old = p.replaces;
    setState(() {
      // Taking off a refused replacement keeps the picture the server still has.
      if (p.refused && old != null) {
        _photos[i] = _TaxiPhoto.remote(old);
        return;
      }
      final id = p.remote?.id ?? old?.id;
      if (id != null) _removedPhotoIds.add(id);
      _photos.removeAt(i);
    });
  }

  Future<void> _pickType() async {
    FocusScope.of(context).unfocus();
    final picked = await TaxiVehicleTypePickerSheet.show(context, selectedId: _vehicleTypeId);
    if (picked == null || !mounted) return;
    setState(() {
      _vehicleTypeId = picked.id;
      _vehicleTypeName = picked.name;
      final d = picked.defaultSeats;
      if (_seats == null && d != null && TaxiOptionSets.seats.contains(d)) _seats = d;
      _unmark(_Ring.type);
      if (_seats != null) _unmark(_Ring.seats);
    });
  }

  @override
  void onPinRefused() => setState(() => _pickedPlace = null);

  Future<void> _searchPlace() async {
    FocusScope.of(context).unfocus();
    final hit = await StayCitySearchSheet.pickPoint(context, allow: (c) => canListPlace(LatLng(c.latitude, c.longitude), c.stateName));
    if (hit == null || !mounted || !pinPlace(LatLng(hit.latitude, hit.longitude))) return;
    setState(() => _pickedPlace = hit.name);
  }

  bool _validateVehicle() {
    if (_vehicleTypeId == null) {
      AppToast.error('Pick a vehicle type');
      _mark(_Ring.type);
      return false;
    }
    if (_seats == null) {
      AppToast.error('Pick the number of seats');
      _mark(_Ring.seats);
      return false;
    }
    final plate = TaxiOptionSets.normalizePlate(_plateCtrl.text);
    if (plate.isEmpty) {
      AppToast.error('Enter your number plate');
      _mark(_Ring.plate);
      _plateFocus.requestFocus();
      return false;
    }
    if (!TaxiOptionSets.isValidPlate(plate)) {
      AppToast.error(TaxiOptionSets.plateHelp);
      _mark(_Ring.plate);
      _plateFocus.requestFocus();
      return false;
    }
    if (!_proofFrozen && !_hasPhoto) {
      AppToast.error('Add a photo that shows the plate');
      _mark(_Ring.photo);
      return false;
    }
    return true;
  }

  bool _validateContact() {
    if ((_dlTyped.isEmpty && !_hasSavedDl) || (_dob == null && !_hasSavedDob)) {
      setState(() => _showRequired = true);
    }
    final dlError = _dlError;
    if (dlError != null) {
      AppToast.error(dlError);
      _reveal(_dlKey);
      _dlFocus.requestFocus();
      return false;
    }
    final dobError = _dobError;
    if (dobError != null) {
      AppToast.error(dobError);
      return false;
    }
    if (!TaxiOptionSets.isValidMobile(_phone)) {
      AppToast.error('Enter a valid 10-digit mobile number');
      _mark(_Ring.phone);
      _phoneFocus.requestFocus();
      return false;
    }
    if (!TaxiOptionSets.isValidMobile(_effectiveWhatsApp)) {
      if (_same) setState(() => _same = false);
      AppToast.error('Enter a valid 10-digit WhatsApp number');
      _mark(_Ring.whatsApp);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _whatsAppFocus.requestFocus();
      });
      return false;
    }
    return true;
  }

  bool _validateBase() {
    if (pinnedOrLiveLocation == null) {
      AppToast.error('Waiting for GPS location. Please enable location and try again.');
      return false;
    }
    if (isResolvingDistrict) return false;
    if (selectedDistrictId == null) {
      if (lastResolveOnboardingClosed) {
        _showOnboardingClosed();
        return false;
      }
      AppToast.error('Pin your base inside a served district');
      _resolvedPin = null;
      setState(() => _ring = _Ring.base);
      return false;
    }
    return true;
  }

  void _goTo(int step) {
    FocusScope.of(context).unfocus();
    if (_step == _base && step != _base) setLocationStepActive(false);
    if (step == _reviewStep) _backToReview = false;
    if (step != _step && _scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _step = step);
  }

  // Back from an edit opened on Review drops the unsaved route and rate and returns there.
  void _back() {
    if (_backToReview) {
      _routes.seed(_ctrl.taxi.value);
      _rate.seed(_ctrl.taxi.value);
      _goTo(_reviewStep);
      return;
    }
    if (_pos > 0) _goTo(_flow[_pos - 1]);
  }

  void _goForward(int next) => _goTo(_backToReview ? _reviewStep : next);

  void _edit(int step) {
    if (_blocked) return;
    _backToReview = true;
    _editSnapshot = _basicSnapshot;
    _goTo(step);
  }

  String get _basicSnapshot => [
        _vehicleTypeId,
        _seats,
        TaxiOptionSets.normalizePlate(_plateCtrl.text),
        _localPhoto?.path,
        _remotePhotoUrl,
        _photosKey,
        _phone,
        _effectiveWhatsApp,
        _dlTyped,
        _dob,
      ].join('|');

  // Vehicle, photos and driver are saved with the base, so a changed edit from Review saves here.
  void _nextFromBasic(int next) {
    if (!_backToReview) {
      _goTo(next);
    } else if (_basicSnapshot == _editSnapshot) {
      _goTo(_reviewStep);
    } else if (selectedDistrictId != null && !isResolvingDistrict) {
      _save();
    } else {
      _goTo(next);
    }
  }

  void _handleNext() {
    if (_blocked) return;
    switch (_step) {
      case _vehicle:
        if (_validateVehicle()) _nextFromBasic(_nextOf);
      case _photosStep:
        widget.photosOnly ? _savePhotos() : _nextFromBasic(_driver);
      case _driver:
        if (_validateContact()) _nextFromBasic(_base);
      case _base:
        _save();
      case _route:
        _saveRoutes();
      case _rateStep:
        _saveRate();
      default:
        _confirmSubmit();
    }
  }

  Future<void> _recoverStep() async {
    _backToReview = false;
    await _ctrl.load();
    if (!mounted) return;
    final t = _ctrl.taxi.value;
    if (t == null || !t.step1Done) {
      _goTo(_vehicle);
    } else if (!t.routesDone) {
      _goTo(_route);
    }
  }

  Future<void> _saveRoutes() async {
    if (_blocked) return;
    FocusScope.of(context).unfocus();
    if (!_routes.validate()) return;
    final payload = _routes.payload();
    _routes.openSingle();
    if (payload.toString() != _savedRoutesKey) {
      _busy = true;
      try {
        final ok = await _ctrl.saveRoutes(payload, quietLimit: true);
        if (!mounted) return;
        if (!ok) {
          final type = _ctrl.lastErrorType;
          if (type == TaxiSetupController.routeLimitType) {
            final limit = _ctrl.lastErrorData['limit'];
            AppToast.info(limit is int ? TaxiGateStrings.upTo(limit) : (_ctrl.lastErrorMessage ?? TaxiSetupStrings.oneRouteOnly));
          } else if (type == 'TaxiStepLocked') {
            await _recoverStep();
          }
          return;
        }
        final saved = _ctrl.taxi.value;
        _routes.seed(saved);
        _savedRoutesKey = TaxiRoutesFormController.keyOf(saved?.routes ?? const []);
      } finally {
        _busy = false;
      }
    }
    if (mounted) _goForward(_rateStep);
  }

  Future<bool> _persistRate() async {
    final rateError = _rate.check();
    if (rateError != null) {
      AppToast.error(rateError);
      if (_step != _rateStep) _goTo(_rateStep);
      return false;
    }
    if (!_rate.dirty && _rate.stored) return true;
    final saved = await _ctrl.saveLocalRate(dayRate: _rate.dayRate, kmPerDay: _rate.kmPerDay);
    if (!mounted) return false;
    if (!saved) {
      if (_ctrl.lastErrorType == 'TaxiStepLocked') await _recoverStep();
      return false;
    }
    _rate.seed(_ctrl.taxi.value);
    return true;
  }

  Future<void> _saveRate() async {
    if (_blocked) return;
    FocusScope.of(context).unfocus();
    _busy = true;
    try {
      if (await _persistRate() && mounted) _goTo(_reviewStep);
    } finally {
      _busy = false;
    }
  }

  Future<void> _confirmSubmit() async {
    if (_blocked) return;
    FocusScope.of(context).unfocus();
    _busy = true;
    bool? send;
    try {
      send = await showTaxiSetupDialog(
        context,
        title: TaxiReviewStrings.confirmTitle,
        body: TaxiReviewStrings.confirmBody,
        cancelLabel: TaxiReviewStrings.notNow,
        confirmLabel: TaxiReviewStrings.send,
      );
    } finally {
      _busy = false;
    }
    if (send == true && mounted) await _submit();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    _busy = true;
    try {
      if (!await _persistRate()) return;
      final t = _ctrl.taxi.value;
      if (t == null || !t.step1Done) {
        AppToast.warning(TaxiSetupStrings.completeVehicle);
        _goTo(_vehicle);
        return;
      }
      if (!t.identityDone) {
        AppToast.warning(TaxiSetupStrings.addLicenceFirst);
        _goTo(_driver);
        return;
      }
      if (!t.routesDone) {
        AppToast.warning(TaxiSetupStrings.addOneRoute);
        _goTo(_route);
        return;
      }
      setState(() => _submitting = true);
      final ok = await _ctrl.submit();
      if (!mounted) return;
      setState(() => _submitting = false);
      void done() {
        final auth = Get.find<AuthController>();
        AppToast.success(TaxiSetupStrings.submittedToast);
        if (_ctrl.mainBelow) {
          Get.until((r) => r.settings.name == AppRoutes.main);
          auth.switchToTab(AppTabs.home);
          return;
        }
        Get.offAllNamed(AppRoutes.main);
        WidgetsBinding.instance.addPostFrameCallback((_) => auth.switchToTab(AppTabs.home));
      }
      if (!ok) {
        final type = _ctrl.lastErrorType;
        if (type == 'TaxiLocked') {
          await _ctrl.load();
          if (!mounted || !(_ctrl.taxi.value?.isPendingReview ?? false)) return;
          await Get.find<AuthController>().refreshProfile();
          if (mounted) done();
        } else if (type == 'OnboardingClosed') {
          _showOnboardingClosed();
        } else if (type == 'TaxiBaseOutsideDistrict') {
          _resolvedPin = null;
          _goTo(_base);
        } else if (type == 'TaxiIdentityRequired') {
          _goTo(_driver);
        } else if (type == 'TaxiStepLocked') {
          await _recoverStep();
        }
        return;
      }
      done();
    } finally {
      _busy = false;
      if (mounted && _submitting) setState(() => _submitting = false);
    }
  }

  Map<String, dynamic> _basicBody(LatLng pin) => {
        'vehicleTypeId': _vehicleTypeId,
        'seats': _seats,
        'numberPlate': TaxiOptionSets.normalizePlate(_plateCtrl.text),
        'contactPhone': _phone,
        'whatsAppNumber': _effectiveWhatsApp,
        'latitude': pin.latitude,
        'longitude': pin.longitude,
        'districtId': selectedDistrictId,
        'cityId': resolvedCityId,
        'drivingLicenceNumber': _dlTyped.isEmpty ? null : _dlTyped,
        'dateOfBirth': _dob == null ? null : TaxiIdentityValidators.isoDate(_dob!),
      };

  Future<bool> _uploadPendingPhoto() async {
    while (true) {
      final file = _localPhoto;
      if (file == null) return true;
      setState(() => _isUploading = true);
      final res = await _ctrl.uploadPlatePhoto(file.path);
      if (!mounted) return false;
      setState(() => _isUploading = false);
      if (res != null) {
        setState(() {
          _localPhoto = null;
          _remotePhotoUrl = res.photoUrl ?? _remotePhotoUrl;
        });
        _uploadedStatus = res.status ?? _uploadedStatus;
        return true;
      }
      if (_ctrl.lastErrorType == TaxiSetupController.proofLockedType) {
        setState(() => _localPhoto = null);
        AppToast.info(TaxiPhotoStrings.plateLockedToast);
        return true;
      }
      final retry = await _askRetry(TaxiPhotoStrings.plateUploadFailedBody);
      if (retry != true || !mounted) {
        if (mounted) _goTo(_vehicle);
        return false;
      }
    }
  }

  Future<bool?> _askRetry(String body) => showTaxiSetupDialog(
        context,
        title: TaxiPhotoStrings.uploadFailedTitle,
        body: body,
        cancelLabel: TaxiPhotoStrings.skip,
        confirmLabel: TaxiPhotoStrings.retry,
        barrierDismissible: false,
      );

  // Taxi photos are saved at the base save point: removals, then new uploads in order, then the cover.
  Future<bool> _syncPhotos() async {
    if (!_photosDirty) return true;
    if (_photos.any((p) => p.refused)) {
      AppToast.error(PhotoCheck.rejected);
      return false;
    }
    List<TaxiPhotoItem>? server;
    Future<bool> deleteRemoved() async {
      for (final id in _removedPhotoIds.toList()) {
        final res = await _ctrl.deletePhoto(id);
        if (!mounted || res == null) return false;
        _removedPhotoIds.remove(id);
        server = res.photos;
      }
      return true;
    }

    // A full set has no free place for the new photo: the replaced ones go first.
    final stored = _photos.where((p) => p.remote != null || p.replaces != null).length + _removedPhotoIds.length;
    if (stored >= TaxiOptionSets.maxPhotos) {
      for (final p in _photos) {
        final old = p.replaces;
        if (old == null) continue;
        _removedPhotoIds.add(old.id);
        p.replaces = null;
      }
    }
    if (!await deleteRemoved()) return false;
    var anyRefused = false;
    var i = 0;
    while (i < _photos.length) {
      final file = _photos[i].local;
      if (file == null) {
        i++;
        continue;
      }
      setState(() => _isUploading = true);
      final res = await _ctrl.addPhoto(file.path);
      if (!mounted) return false;
      setState(() => _isUploading = false);
      final id = res?.createdId;
      if (res != null && id != null) {
        final url = res.createdUrl ?? res.photos.firstWhereOrNull((p) => p.id == id)?.url ?? '';
        final old = _photos[i].replaces;
        setState(() => _photos[i] = _TaxiPhoto.remote(TaxiPhotoItem(id: id, url: url)));
        server = res.photos;
        if (old != null) {
          _removedPhotoIds.add(old.id);
          if (!await deleteRemoved()) return false;
        }
        i++;
        continue;
      }
      if (_ctrl.lastErrorType == PhotoCheck.rejectedType) {
        setState(() => _photos[i].refused = true);
        anyRefused = true;
        i++;
        continue;
      }
      if (_ctrl.lastErrorType == TaxiSetupController.photoLimitType) {
        AppToast.info(TaxiPhotoStrings.upTo(TaxiOptionSets.maxPhotos));
        setState(() {
          for (var k = _photos.length - 1; k >= 0; k--) {
            final p = _photos[k];
            if (p.local == null) continue;
            final old = p.replaces;
            old == null ? _photos.removeAt(k) : _photos[k] = _TaxiPhoto.remote(old);
          }
        });
        break;
      }
      final retry = await _askRetry(TaxiPhotoStrings.photosUploadFailedBody);
      if (!mounted) return false;
      if (retry != true) {
        final old = _photos[i].replaces;
        setState(() => old == null ? _photos.removeAt(i) : _photos[i] = _TaxiPhoto.remote(old));
      }
    }
    // The refused photos stay in their places for the driver to change.
    if (anyRefused) return false;
    final order = server ?? _ctrl.taxi.value?.displayPhotos ?? const <TaxiPhotoItem>[];
    final cover = _photos.isEmpty ? null : _photos.first.remote?.id;
    if (cover != null && (order.isEmpty || order.first.id != cover)) {
      final res = await _ctrl.makeCover(cover);
      if (!mounted || res == null) return false;
    }
    _initPhotosKey = _photosKey;
    return true;
  }

  Future<void> _save() async {
    if (_blocked) return;
    if (!_validateVehicle()) {
      _goTo(_vehicle);
      return;
    }
    if (!_validateContact()) {
      _goTo(_driver);
      return;
    }
    if (!_validateBase()) return;
    if (widget.onboarding &&
        _localPhoto == null &&
        !_photosDirty &&
        (_ctrl.taxi.value?.step1Done ?? false) &&
        _savedBasicKey == _basicBody(pinnedOrLiveLocation!).toString()) {
      _goForward(_route);
      return;
    }
    final review = _wasApproved && _needsReview;
    if (review && !await TaxiReviewSheet.ask(context)) return;
    if (!mounted) return;
    final pin = pinnedOrLiveLocation!;
    _busy = true;
    try {
      final existing = _ctrl.taxi.value;
      // On an Approved taxi the upload flips it to review, which locks basic, so basic goes first there.
      if (_localPhoto != null && existing != null && !existing.isApproved) {
        if (!await _uploadPendingPhoto()) return;
      }
      final body = _basicBody(pin);
      final key = body.toString();
      if (_savedBasicKey != key) {
        final ok = await _ctrl.saveBasic(body);
        if (!mounted) return;
        if (!ok) {
          final type = _ctrl.lastErrorType;
          final message = _ctrl.lastErrorMessage;
          if (type == 'TaxiPlateTaken') {
            _goTo(_vehicle);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _plateFocus.requestFocus();
            });
          } else if (TaxiIdentityValidators.dobServerMessages.contains(message)) {
            _serverDobError = message;
            _goTo(_driver);
          } else if (TaxiIdentityValidators.dlServerMessages.contains(message) || type == 'TaxiIdentityRequired') {
            if (message != null && TaxiIdentityValidators.dlServerMessages.contains(message)) _serverDlError = message;
            _goTo(_driver);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _dlFocus.requestFocus();
            });
          } else if (type == 'OnboardingClosed') {
            _showOnboardingClosed();
          } else if (type == 'TaxiBaseOutsideDistrict') {
            _resolvedPin = null;
            setState(() {});
          }
          return;
        }
        _savedBasicKey = key;
      }
      if (_localPhoto != null && !await _uploadPendingPhoto()) return;
      if (!await _syncPhotos()) return;

      setState(() => _isFinalizing = true);
      await _ctrl.load();
      if (!mounted) return;
      _seedPhotos(_ctrl.taxi.value);
      setState(() => _isFinalizing = false);
      final status = _ctrl.taxi.value?.status ?? _uploadedStatus;
      TaxiDriverDeps.refreshHome().ignore();
      if (widget.onboarding) {
        _routes.refreshDefaultFrom();
        _goForward(_route);
        return;
      }
      Get.back();
      if (review && status == TaxiStatus.pendingReview) {
        AppToast.info('Sent back for review');
      } else {
        AppToast.success('Taxi details saved');
      }
    } finally {
      _busy = false;
      if (mounted && (_isUploading || _isFinalizing)) {
        setState(() {
          _isUploading = false;
          _isFinalizing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_step == _base) _scheduleBaseResolve();
    final reverse = _step < _prevStep;
    _prevStep = _step;
    final onBase = _step == _base;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !PinHowTo.isOpen) _onBack();
      },
      child: Stack(children: [
        if (widget.onboarding)
          PageTransitionSwitcher(
            duration: templateTransitionDuration,
            reverse: reverse,
            transitionBuilder: (child, animation, secondaryAnimation) => SharedAxisTransition(
              fillColor: OnbLook.deep,
              animation: animation,
              secondaryAnimation: secondaryAnimation,
              transitionType: SharedAxisTransitionType.horizontal,
              child: child,
            ),
            child: onBase ? _obBasePage() : _wizardPage(),
          )
        else
          Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: DesignColors.scaffold,
          body: KeyboardShield(
            child: KitStatusBar(
              lightIcons: false,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: FlowLook.pageGradient(_tone)),
                child: PageTransitionSwitcher(
                  duration: templateTransitionDuration,
                  reverse: reverse,
                  transitionBuilder: (child, animation, secondaryAnimation) => SharedAxisTransition(
                    fillColor: Colors.transparent,
                    animation: animation,
                    secondaryAnimation: secondaryAnimation,
                    transitionType: SharedAxisTransitionType.horizontal,
                    child: child,
                  ),
                  child: onBase ? _basePage() : _formPage(),
                ),
              ),
            ),
          ),
          bottomNavigationBar: onBase ? null : KeyboardDock(child: _footer()),
        ),
        if (_isUploading)
          const SetupBusy(message: PhotoWaitOverlay.title, caption: TaxiPhotoStrings.uploadingPhoto, tone: KitTone.brand, art: ListingArt.camera),
        Obx(() => _ctrl.isSaving.value
            ? (_submitting
                ? const SetupBusy(message: TaxiSetupStrings.submitting, tone: KitTone.brand, art: ListingArt.key)
                : const SetupBusy(message: 'Saving your taxi...', tone: KitTone.brand, art: ListingArt.taxi))
            : const SizedBox.shrink()),
        if (_isFinalizing) const SetupBusy(message: 'Please wait...', tone: KitTone.brand, art: ListingArt.taxi),
      ]),
    );
  }

  Widget _roundButton({required Key key, required IconData icon, required String label, required VoidCallback onTap}) {
    final size = PageHeader3D.buttonSize;
    return Tap3D(
      key: key,
      onTap: onTap,
      label: label,
      exclude: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow)),
        child: Icon(icon, size: DS.s(28), color: _tone.text),
      ),
    );
  }

  Widget _backButton() => _roundButton(
        key: TaxiWizardKeys.back,
        icon: Icons.chevron_left_rounded,
        label: MaterialLocalizations.of(context).backButtonTooltip,
        onTap: _onBack,
      );

  Widget _header() => Padding(
        padding: DS.insets(l: 18, t: 8, r: 18),
        child: Row(children: [
          _backButton(),
          if (_flow.length > 1) ...[
            Gap.h(14),
            Expanded(child: FlowStepBar(tone: _tone, count: _flow.length, index: _pos, inline: true)),
          ],
        ]),
      );

  ({String title, String sub}) get _question => switch (_step) {
        _vehicle => (title: TaxiSetupStrings.vehicleHeading, sub: TaxiSetupStrings.vehicleSub),
        _photosStep => (title: TaxiPhotoStrings.photosTitle, sub: TaxiPhotoStrings.photosSub),
        _driver => (title: TaxiSetupStrings.driverHeading, sub: TaxiSetupStrings.driverSub),
        _route => (title: TaxiSetupStrings.routeTitleOne, sub: TaxiSetupStrings.addOneRoute),
        _rateStep => (title: TaxiSetupStrings.rateTitle, sub: TaxiSetupStrings.rateSub),
        _ => (title: TaxiReviewStrings.title, sub: TaxiReviewStrings.sub),
      };

  Widget _formPage() {
    final q = _question;
    return SafeArea(
      key: ValueKey(_step),
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: FlowLook.maxWidth),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _header(),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: DS.s(24)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  QuestionBlock(title: q.title, sub: q.sub, tone: _tone),
                  Padding(
                    padding: DS.gapInsets(l: 20, t: 24, r: 20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _stepFields()),
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  List<Widget> _stepFields() => switch (_step) {
        _vehicle => _vehicleFields(),
        _photosStep => _photoFields(),
        _driver => _driverFields(),
        _ => const [],
      };

  String get _primaryLabel {
    if (!widget.onboarding) return _step == _base || widget.photosOnly ? TaxiSetupStrings.save : TaxiSetupStrings.next;
    if (_step == _base) return TaxiSetupStrings.confirmLocation;
    return _step == _reviewStep ? TaxiSetupStrings.submit : TaxiSetupStrings.next;
  }

  // Mock `.foot`: the toast dock and one pinned button; only the button rides above the keyboard.
  Widget _footer() => Obx(() {
        final saving = _ctrl.isSaving.value;
        final disabled = saving || _isFinalizing || _isUploading || (_step == _base && isResolvingDistrict);
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const ToastDock(),
          FlowCta(
            label: _primaryLabel,
            tone: _tone,
            onNext: disabled ? null : _handleNext,
            loading: saving || _isFinalizing,
          ),
        ]);
      });

  Widget _note(String text, {bool accent = false, double top = 10}) => Padding(
        padding: EdgeInsets.only(top: DS.gv(top), left: DS.s(4)),
        child: Text(text, style: accent ? Ink3D.text(11.5, FontWeight.w600, _tone.text, height: 1.4, letterSpacing: 0) : FieldMessage.helperStyle),
      );

  Widget _label(String text, {bool first = false, bool required = false}) => FieldLabel(text, first: first, requiredMark: required);

  Widget _ringed(_Ring ring, Widget child) => KeyedSubtree(key: _cardKeys[ring], child: child);

  static String _line(List<String?> parts) => parts.where((p) => p != null && p.trim().isNotEmpty).join(' · ');

  List<({String title, String detail, int step})> _reviewData({bool vehicleOnly = false}) {
    final t = _ctrl.taxi.value;
    final route = (t?.routes.isNotEmpty ?? false) ? t!.routes.first : null;
    final rate = t?.localDayRate, km = t?.localDayKm;
    final seats = t?.seats;
    final phone = t?.contactPhone ?? '';
    final name = Get.find<AuthController>().user.value?.name?.trim() ?? '';
    return [
      (
        title: TaxiReviewStrings.vehicle,
        detail: _line([
          t?.vehicleTypeName ?? _types.nameOf(t?.vehicleTypeId),
          if (!vehicleOnly) seats == null ? null : TaxiReviewStrings.seats(TaxiOptionSets.seatsLabel(seats)),
          if (!vehicleOnly) t?.plateDisplay ?? t?.numberPlate,
        ]),
        step: _vehicle,
      ),
      (title: TaxiReviewStrings.photos, detail: TaxiPhotoStrings.reviewLine(t?.displayPhotos.length ?? 0), step: _photosStep),
      (
        title: TaxiReviewStrings.driver,
        detail: TaxiReviewStrings.driverLine(
          lead: name.isNotEmpty ? name : (phone.isEmpty ? null : '+91 $phone'),
          licence: t?.hasDrivingLicence ?? false,
        ),
        step: _driver,
      ),
      (title: TaxiReviewStrings.base, detail: t?.baseLabel ?? '', step: _base),
      (
        title: TaxiReviewStrings.route,
        detail: route == null ? '' : _line([TaxiReviewStrings.routeLine(route.fromName, route.toName), Money.exact(route.fare)]),
        step: _route,
      ),
      (
        title: TaxiReviewStrings.dayRate,
        detail: rate == null || km == null ? '' : TaxiReviewStrings.rateLine(Money.exact(rate), km),
        step: _rateStep,
      ),
    ];
  }

  // Edit and Manage photos pages: white cards on the page gradient.
  Widget _card(List<Widget> children) => PlainCard(
        margin: DS.gapInsets(b: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  Widget _cardTitle(String text) => Padding(
        padding: DS.insets(l: 8, b: 8),
        child: Semantics(header: true, child: Text(text, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
      );

  List<Widget> _vehicleFields() => [
        _card([
        _ringed(
          _Ring.type,
          PillPickerField(
            tone: _tone,
            label: TaxiSetupStrings.vehicleType,
            raised: true,
            requiredMark: true,
            value: _vehicleTypeId == null ? null : (_vehicleTypeName ?? _types.nameOf(_vehicleTypeId)),
            hint: 'Select',
            errorRing: _ring == _Ring.type,
            onTap: _pickType,
          ),
        ),
        _label('Seats', required: true),
        _ringed(
          _Ring.seats,
          SegmentPills(
            tone: _tone,
            labels: [for (final s in TaxiOptionSets.seats) TaxiOptionSets.seatsLabel(s)],
            selected: _seats == null ? null : TaxiOptionSets.seats.indexOf(_seats!),
            errorRing: _ring == _Ring.seats,
            onTap: (i) => setState(() {
              _seats = TaxiOptionSets.seats[i];
              _unmark(_Ring.seats);
            }),
          ),
        ),
        ]),
        _card([
        _label(TaxiSetupStrings.plateNumber, first: true, required: true),
        _ringed(
          _Ring.plate,
          Column(key: TaxiWizardKeys.plateField, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(
              controller: _plateCtrl,
              focusNode: _plateFocus,
              readOnly: _proofLocked,
              cursorColor: _tone.g2,
              inputFormatters: TaxiOptionSets.plateInputFormatters,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              enableSuggestions: false,
              scrollPadding: EdgeInsets.all(DS.s(FlowLook.scrollPad)),
              onChanged: (_) {
                if (_ring == _Ring.plate) setState(() => _ring = null);
              },
              style: PillField.textStyle.copyWith(letterSpacing: 1.5, fontWeight: FontWeight.w600),
              decoration: _ring == _Ring.plate
                  ? PillField.decoration(tone: _tone, hint: 'e.g. UK 07 TA 1234').copyWith(error: const SizedBox.shrink())
                  : PillField.decoration(tone: _tone, hint: 'e.g. UK 07 TA 1234'),
            ),
            if (_proofLocked)
              _note(TaxiPhotoStrings.plateNumberLockedNote, accent: true)
            else if (_isApproved)
              _note(TaxiPhotoStrings.plateReviewNote, accent: true),
          ]),
        ),
        _label(TaxiPhotoStrings.plateTitle, required: !_proofFrozen),
        _ringed(_Ring.photo, KeyedSubtree(key: TaxiWizardKeys.plateBlock, child: _proofBlock())),
        ]),
      ];

  Widget _grid(List<Widget> tiles) => GridView.count(
        crossAxisCount: 3,
        crossAxisSpacing: DS.gh(10),
        mainAxisSpacing: DS.gv(10),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        clipBehavior: Clip.none,
        children: tiles,
      );

  Widget _proofBlock() {
    final locked = _proofLocked;
    final frozen = _proofFrozen;
    final remote = _remotePhotoUrl;
    final tiles = <Widget>[
      if (frozen) ...[
        if (remote != null && remote.isNotEmpty)
          TaxiPlateTile(
            tone: _tone,
            label: locked ? TaxiPhotoStrings.verifiedBand : TaxiPhotoStrings.plateBand,
            verified: true,
            onRemove: null,
            photo: _photoTile(url: remote, memoryOnly: true),
          ),
      ] else ...[
        if (_hasPhoto)
          TaxiPlateTile(tone: _tone, label: TaxiPhotoStrings.plateBand, onRemove: _blocked ? null : _removePhoto, photo: _photoTile(local: _localPhoto, url: remote, memoryOnly: true)),
        TaxiAddPhotoTile(tone: _tone, label: TaxiPhotoStrings.add, error: _ring == _Ring.photo, onTap: _blocked ? null : _pickPhoto),
      ],
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (tiles.isNotEmpty) _grid(tiles),
      locked ? _note(TaxiPhotoStrings.plateLockedNote, accent: true) : _note('${TaxiSetupStrings.plateMustShow}.'),
    ]);
  }

  // Manage photos: meter on the card, a big cover and three slots, Change on every photo.
  List<Widget> _photoFields() => [
        _card([
          Padding(
            padding: DS.insets(l: 4, r: 4, b: 10),
            child: Row(children: [
              Expanded(child: Text(TaxiPhotoStrings.photosLabel, style: Ink3D.text(12.5, FontWeight.w600, Form3D.label, letterSpacing: 0))),
              Gap.h(8),
              Text(TaxiPhotoStrings.meter(_photos.length, TaxiOptionSets.maxPhotos),
                  key: TaxiWizardKeys.photosMeter, style: Ink3D.text(12.5, FontWeight.w700, _tone.text, letterSpacing: 0)),
            ]),
          ),
          ..._photoSlots(),
        ]),
      ];

  List<Widget> _photoSlots() {
    const max = TaxiOptionSets.maxPhotos;
    Widget slot(int i) {
      final cover = i == 0;
      final next = _photos.isNotEmpty && i == _photos.length;
      final view = TaxiObSlot(
        height: cover ? 196 : 96,
        // The refused line needs the place of the Cover tag.
        coverLabel: cover && !(i < _photos.length && _photos[i].refused) ? TaxiPhotoStrings.cover : null,
        text: widget.photosOnly && i == _photos.length ? (_photos.isEmpty ? TaxiPhotoStrings.addTaxiPhotos : TaxiPhotoStrings.addPhoto) : null,
        addLabel: _photos.isEmpty && cover ? '${TaxiPhotoStrings.addTaxiPhotos}, ${TaxiPhotoStrings.cameraOrGallery}' : TaxiPhotoStrings.addPhoto,
        onAdd: _blocked ? null : _addTaxiPhotos,
        photo: i < _photos.length
            ? PhotoTile3D(
                key: ValueKey('taxi_photo_${_photos[i].key}'),
                image: _photoTile(local: _photos[i].local, url: _photos[i].remote?.url),
                removeTooltip: TaxiPhotoStrings.removePhoto,
                onRemove: _blocked ? null : () => _removeTaxiPhoto(i),
                changeLabel: TaxiPhotoStrings.change,
                onChange: widget.photosOnly && !_blocked ? () => _replaceTaxiPhoto(i) : null,
                error: _photos[i].refused ? PhotoCheck.rejected : null,
                onErrorTap: _blocked ? null : () => _replaceTaxiPhoto(i),
              )
            : null,
      );
      if (_photos.isEmpty && cover) return KeyedSubtree(key: TaxiWizardKeys.photosDrop, child: view);
      if (next) return KeyedSubtree(key: TaxiWizardKeys.photosAdd, child: view);
      return view;
    }

    return [
      slot(0),
      SizedBox(height: DS.s(10)),
      Row(children: [
        for (var i = 1; i < max; i++) ...[
          if (i > 1) SizedBox(width: DS.s(10)),
          Expanded(child: slot(i)),
        ],
      ]),
    ];
  }

  Widget _photoTile({File? local, String? url, bool memoryOnly = false}) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : MediaQuery.sizeOf(context).width / 3;
        final decode = TaxiPlateDecode.width(w, MediaQuery.devicePixelRatioOf(context));
        final fallback = Container(color: _tone.tint, padding: DS.all(16), child: Image.asset(ListingArt.taxi));
        if (local != null) return Image.file(local, fit: BoxFit.cover, cacheWidth: decode, width: double.infinity, height: double.infinity);
        if (url == null || url.isEmpty) return fallback;
        if (memoryOnly) {
          return Image.network(
            url,
            cacheWidth: decode,
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.cover,
            loadingBuilder: (_, child, progress) => progress == null ? child : ColoredBox(color: _tone.tint),
            errorBuilder: (_, _, _) => fallback,
          );
        }
        return CachedNetworkImage(
          imageUrl: url,
          memCacheWidth: decode,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          placeholder: (_, _) => ColoredBox(color: _tone.tint),
          errorWidget: (_, _, _) => fallback,
        );
      });

  Future<void> _pickDob() async {
    FocusScope.of(context).unfocus();
    final today = TaxiIdentityValidators.todayIst();
    final last = TaxiIdentityValidators.yearsBefore(today, TaxiIdentityValidators.minAgeYears);
    final first = TaxiIdentityValidators.yearsBefore(today, TaxiIdentityValidators.maxAgeYears);
    var initial = _dob ?? TaxiIdentityValidators.yearsBefore(today, 25);
    if (initial.isAfter(last)) initial = last;
    if (initial.isBefore(first)) initial = first;
    final picked = await TemplateCalendarPopup.pickDate(
      context,
      initial: initial,
      first: first,
      last: last,
      label: 'Date of birth',
      tone: KitTone.brand,
    );
    if (picked != null && mounted) {
      setState(() {
        _dob = TaxiIdentityValidators.dateOnly(picked);
        _serverDobError = null;
        if (_serverDlError == TaxiIdentityValidators.dlYearMessage) _serverDlError = null;
      });
    }
  }

  List<Widget> _driverFields() {
    final savedDl = _hasSavedDl && _dlCtrl.text.isEmpty;
    final dlError = _dlError;
    return [
      _card([
      _cardTitle(TaxiSetupStrings.progressLabels[1]),
      KeyedSubtree(
        key: _dlKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _label(TaxiSetupStrings.licenceNumber, first: true, required: true),
          TextFormField(
            controller: _dlCtrl,
            focusNode: _dlFocus,
            cursorColor: _tone.g2,
            inputFormatters: TaxiIdentityValidators.dlInputFormatters,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            scrollPadding: EdgeInsets.all(DS.s(FlowLook.scrollPad)),
            onChanged: (_) => setState(() => _serverDlError = null),
            style: PillField.textStyle.copyWith(letterSpacing: 1.5, fontWeight: FontWeight.w600),
            decoration: PillField.decoration(
              tone: _tone,
              hint: 'UK07 20150012345',
              errorText: dlError,
              suffix: savedDl ? Text('Saved', style: Ink3D.text(12, FontWeight.w700, _tone.text, letterSpacing: 0)) : null,
            ),
          ),
          if (savedDl && dlError == null) _note(TaxiIdentityValidators.savedHelp, accent: true),
          if (dlError == null) _note(TaxiSetupStrings.dlShortHelp),
          if (_isApproved) _note('Changing the licence or date of birth sends your taxi back to review.', accent: true),
        ]),
      ),
      PillPickerField(
        tone: _tone,
        label: TaxiSetupStrings.dateOfBirth,
        firstLabel: false,
        raised: true,
        requiredMark: true,
        value: _dob != null
            ? TaxiIdentityValidators.displayDate(_dob!)
            : _hasSavedDob
                ? 'Saved · Tap to change'
                : null,
        hint: 'Select date',
        errorText: _dobError,
        onTap: _pickDob,
      ),
      if (_dobError == null) _note(TaxiSetupStrings.keptShort, top: 0),
      ]),
      _card([
      _cardTitle(TaxiSetupStrings.progressLabels[2]),
      _ringed(
        _Ring.phone,
        PillField(
          tone: _tone,
          label: TaxiSetupStrings.phone,
          requiredMark: true,
          controller: _phoneCtrl,
          focusNode: _phoneFocus,
          keyboardType: TextInputType.phone,
          inputFormatters: TaxiOptionSets.phoneInputFormatters,
          prefixText: '+91',
          hint: '10-digit mobile',
          errorRing: _ring == _Ring.phone,
          onChanged: (_) {
            if (_ring == _Ring.phone) setState(() => _ring = null);
          },
        ),
      ),
      PillField(
        key: _cardKeys[_Ring.whatsApp],
        tone: _tone,
        label: 'WhatsApp Number',
        requiredMark: true,
        firstLabel: false,
        fieldKey: ValueKey(_same),
        controller: _same ? _phoneCtrl : _whatsAppCtrl,
        focusNode: _same ? null : _whatsAppFocus,
        enabled: !_same,
        keyboardType: TextInputType.phone,
        inputFormatters: TaxiOptionSets.phoneInputFormatters,
        prefixText: '+91',
        hint: '10-digit WhatsApp',
        errorRing: _ring == _Ring.whatsApp,
        onChanged: (_) {
          if (_ring == _Ring.whatsApp) setState(() => _ring = null);
        },
      ),
      Gap.v(10),
      ToggleRow(
        tone: _tone,
        label: 'Same as my login number',
        value: _same,
        onChanged: (v) => setState(() {
          _same = v;
          if (!v && _whatsAppCtrl.text.isEmpty) _whatsAppCtrl.text = _phone;
        }),
      ),
      _note(TaxiSetupStrings.contactNote),
      ]),
    ];
  }

  // Onboarding pages of the approved mock; the edit and Manage photos pages keep the older look.
  Widget _wizardPage() {
    final q = _question;
    final menu = _gatedFirst;
    return OnbShell(
      key: const ValueKey('taxi_ob_form'),
      title: q.title,
      sub: q.sub,
      scroll: _scroll,
      segments: _flow.length,
      segment: _pos,
      onBack: menu ? null : _onBack,
      onMenu: menu ? (_) => _openMenu() : null,
      backLabel: MaterialLocalizations.of(context).backButtonTooltip,
      menuLabel: TaxiSetupStrings.menu,
      body: TweenAnimationBuilder<double>(
        key: ValueKey(_step),
        tween: Tween(begin: 0, end: 1),
        duration: templateTransitionDuration,
        builder: (_, v, child) => Opacity(opacity: v, child: child),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _wizardFields()),
      ),
      footer: Obx(() {
        final saving = _ctrl.isSaving.value;
        final disabled = saving || _isFinalizing || _isUploading;
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const ToastDock(),
          OnbBottom(label: _primaryLabel, onTap: disabled ? null : _handleNext, enabled: !disabled, loading: saving || _isFinalizing),
        ]);
      }),
    );
  }

  List<Widget> _wizardFields() => switch (_step) {
        _vehicle => _obVehicleFields(),
        _photosStep => _obPhotoFields(),
        _driver => _obDriverFields(),
        _route => [TaxiRouteFormCard(controller: _routes, tone: _tone, flat: true)],
        _rateStep => [TaxiLocalRateCard(controller: _rate, tone: _tone, flat: true)],
        _ => _obReview(),
      };

  List<Widget> _obVehicleFields() => [
        if (_ctrl.taxi.value?.isRejected ?? false)
          Padding(
            padding: EdgeInsets.only(bottom: DS.s(6)),
            child: FormNoteCard(
              tone: ListingTone.cC,
              art: ListingArt.warning,
              title: TaxiSetupStrings.notApproved,
              body: _ctrl.taxi.value?.rejectedReason,
              titleColor: Form3D.errorText,
            ),
          ),
        _ringed(
          _Ring.type,
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const OnbLabel(TaxiSetupStrings.vehicleType, required: true, top: false),
            TaxiObPicker(
              value: _vehicleTypeId == null ? null : (_vehicleTypeName ?? _types.nameOf(_vehicleTypeId)),
              hint: 'Select',
              bad: _ring == _Ring.type,
              onTap: _pickType,
            ),
          ]),
        ),
        const OnbLabel('Seats', required: true),
        _ringed(
          _Ring.seats,
          TaxiObChips(
            labels: [for (final s in TaxiOptionSets.seats) TaxiOptionSets.seatsLabel(s)],
            selected: _seats == null ? null : TaxiOptionSets.seats.indexOf(_seats!),
            error: _ring == _Ring.seats,
            onTap: (i) => setState(() {
              _seats = TaxiOptionSets.seats[i];
              _unmark(_Ring.seats);
            }),
          ),
        ),
        const OnbLabel(TaxiSetupStrings.plateNumber, required: true),
        _ringed(
          _Ring.plate,
          Column(key: TaxiWizardKeys.plateField, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TaxiObField(
              bad: _ring == _Ring.plate,
              locked: _proofLocked,
              input: TaxiObInput(
                controller: _plateCtrl,
                focusNode: _plateFocus,
                hint: 'e.g. UK 07 TA 1234',
                readOnly: _proofLocked,
                formatters: TaxiOptionSets.plateInputFormatters,
                capitalization: TextCapitalization.characters,
                suggestions: false,
                letterSpacing: 1.5,
                onChanged: (_) {
                  if (_ring == _Ring.plate) setState(() => _ring = null);
                },
              ),
            ),
            if (_proofLocked)
              const TaxiObHint(TaxiPhotoStrings.plateNumberLockedNote, accent: true)
            else if (_isApproved)
              const TaxiObHint(TaxiPhotoStrings.plateReviewNote, accent: true),
          ]),
        ),
        OnbLabel(TaxiPhotoStrings.plateTitle, required: !_proofFrozen),
        _ringed(_Ring.photo, KeyedSubtree(key: TaxiWizardKeys.plateBlock, child: _obProofBlock())),
      ];

  Widget _obProofBlock() {
    final remote = _remotePhotoUrl;
    Widget box(Widget child) => SizedBox(width: DS.s(96), height: DS.s(96), child: child);
    final tiles = <Widget>[
      if (_proofFrozen) ...[
        if (remote != null && remote.isNotEmpty)
          box(TaxiPlateTile(
            tone: _tone,
            label: _proofLocked ? TaxiPhotoStrings.verifiedBand : TaxiPhotoStrings.plateBand,
            verified: true,
            onRemove: null,
            photo: _photoTile(url: remote, memoryOnly: true),
          )),
      ] else ...[
        if (_hasPhoto)
          box(TaxiPlateTile(tone: _tone, label: TaxiPhotoStrings.plateBand, onRemove: _blocked ? null : _removePhoto, photo: _photoTile(local: _localPhoto, url: remote, memoryOnly: true))),
        box(TaxiObAddTile(label: TaxiPhotoStrings.add, error: _ring == _Ring.photo, onTap: _blocked ? null : _pickPhoto)),
      ],
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (tiles.isNotEmpty) Wrap(spacing: DS.s(12), runSpacing: DS.s(12), children: tiles),
      _proofLocked ? const TaxiObHint(TaxiPhotoStrings.plateLockedNote, accent: true) : const TaxiObHint('${TaxiSetupStrings.plateMustShow}.'),
    ]);
  }

  List<Widget> _obPhotoFields() => [
        OnbLabel(
          TaxiPhotoStrings.photosLabel,
          top: false,
          trailing: OnbTextAction(tapKey: TaxiWizardKeys.photosSkip, label: TaxiSetupStrings.skip, onTap: _blocked ? null : () => _nextFromBasic(_driver)),
        ),
        ..._photoSlots(),
        Padding(
          padding: EdgeInsets.fromLTRB(DS.s(4), DS.s(8), DS.s(4), 0),
          child: Text(TaxiPhotoStrings.meter(_photos.length, TaxiOptionSets.maxPhotos),
              key: TaxiWizardKeys.photosMeter, textAlign: TextAlign.end, style: Ink3D.text(12.5, FontWeight.w700, OnbLook.navy, letterSpacing: 0)),
        ),
        const TaxiObHint(TaxiPhotoStrings.cameraOrGallery, center: true),
      ];

  List<Widget> _obDriverFields() {
    final savedDl = _hasSavedDl && _dlCtrl.text.isEmpty;
    final dlError = _dlError;
    final dobError = _dobError;
    final dob = _dob != null
        ? TaxiIdentityValidators.displayDate(_dob!)
        : _hasSavedDob
            ? 'Saved · Tap to change'
            : null;
    void unring(_Ring ring) {
      if (_ring == ring) setState(() => _ring = null);
    }

    return [
      OnbLabel(TaxiSetupStrings.progressLabels[1], top: false),
      OnbGroupCard(children: [
        KeyedSubtree(
          key: _dlKey,
          child: TaxiObRow(
            label: TaxiSetupStrings.licenceNumber,
            error: dlError,
            onTap: _dlFocus.requestFocus,
            trailing: savedDl ? Text('Saved', style: Ink3D.text(12, FontWeight.w700, OnbLook.navy, letterSpacing: 0)) : null,
            child: TaxiObInput(
              controller: _dlCtrl,
              focusNode: _dlFocus,
              hint: 'UK07 20150012345',
              formatters: TaxiIdentityValidators.dlInputFormatters,
              capitalization: TextCapitalization.characters,
              suggestions: false,
              letterSpacing: 1.5,
              onChanged: (_) => setState(() => _serverDlError = null),
            ),
          ),
        ),
        Semantics(
          button: true,
          child: TaxiObRow(
            label: TaxiSetupStrings.dateOfBirth,
            error: dobError,
            onTap: _pickDob,
            trailing: Icon(Icons.keyboard_arrow_down_rounded, size: DS.s(22), color: OnbLook.navy),
            child: Text(dob ?? 'Select date', style: dob == null ? OnbLook.hintStyle : OnbLook.valueStyle),
          ),
        ),
      ]),
      if (savedDl && dlError == null) const TaxiObHint(TaxiIdentityValidators.savedHelp, accent: true),
      if (dlError == null) const TaxiObHint(TaxiSetupStrings.dlShortHelp),
      if (dobError == null) const TaxiObHint(TaxiSetupStrings.keptShort),
      if (_isApproved) const TaxiObHint('Changing the licence or date of birth sends your taxi back to review.', accent: true),
      OnbLabel(TaxiSetupStrings.progressLabels[2]),
      OnbGroupCard(children: [
        _ringed(
          _Ring.phone,
          TaxiObRow(
            label: TaxiSetupStrings.phone,
            bad: _ring == _Ring.phone,
            onTap: _phoneFocus.requestFocus,
            child: TaxiObInput(
              controller: _phoneCtrl,
              focusNode: _phoneFocus,
              hint: '10-digit mobile',
              prefix: '+91',
              keyboardType: TextInputType.phone,
              formatters: TaxiOptionSets.phoneInputFormatters,
              onChanged: (_) => unring(_Ring.phone),
            ),
          ),
        ),
        _ringed(
          _Ring.whatsApp,
          TaxiObRow(
            label: 'WhatsApp Number',
            bad: _ring == _Ring.whatsApp,
            onTap: _same ? null : _whatsAppFocus.requestFocus,
            child: TaxiObInput(
              fieldKey: ValueKey(_same),
              controller: _same ? _phoneCtrl : _whatsAppCtrl,
              focusNode: _same ? null : _whatsAppFocus,
              enabled: !_same,
              hint: '10-digit WhatsApp',
              prefix: '+91',
              keyboardType: TextInputType.phone,
              formatters: TaxiOptionSets.phoneInputFormatters,
              onChanged: (_) => unring(_Ring.whatsApp),
            ),
          ),
        ),
        Padding(
          padding: DS.sym(h: 16, v: 6),
          child: ToggleRow(
            tone: _tone,
            label: 'Same as my login number',
            value: _same,
            onChanged: (v) => setState(() {
              _same = v;
              if (!v && _whatsAppCtrl.text.isEmpty) _whatsAppCtrl.text = _phone;
            }),
          ),
        ),
      ]),
      const TaxiObHint(TaxiSetupStrings.contactNote),
    ];
  }

  Widget _obReviewRow({required String title, required String detail, required int step}) => Padding(
        key: TaxiWizardKeys.reviewRow(step),
        padding: DS.sym(h: 14, v: 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: OnbLook.captionStyle),
              if (detail.isNotEmpty)
                Text(detail, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w600, Ink3D.title, height: 1.35, letterSpacing: 0)),
            ]),
          ),
          SizedBox(width: DS.s(10)),
          OnbTextAction(label: TaxiReviewStrings.edit, onTap: () => _edit(step)),
        ]),
      );

  List<Widget> _obReview() {
    final t = _ctrl.taxi.value;
    final seats = t?.seats;
    return [
      TaxiObReviewHead(
        name: t?.vehicleTypeName ?? _types.nameOf(t?.vehicleTypeId) ?? '',
        line: _line([seats == null ? null : TaxiReviewStrings.seats(TaxiOptionSets.seatsLabel(seats)), t?.plateDisplay ?? t?.numberPlate]),
      ),
      SizedBox(height: DS.s(10)),
      OnbGroupCard(children: [
        for (final r in _reviewData(vehicleOnly: true)) _obReviewRow(title: r.title, detail: r.detail, step: r.step),
      ]),
    ];
  }

  // Mock TD4: the map fills the screen; bar, back and city search float on top; the confirm card sits at the bottom.
  Widget _obBasePage() {
    final me = userLocation;
    final s = _baseState();
    final ring = _ring == _Ring.base && s.district == null && !s.resolving;
    final safe = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      key: const ValueKey(TaxiWizardStep.base),
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Form3D.fillOff,
        body: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Stack(children: [
            Positioned.fill(child: _baseMap(me)),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: safe + DS.s(130),
              child: const IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: TaxiObLook.mapScrim))),
            ),
            Positioned(
              left: DS.s(16),
              right: DS.s(16),
              top: safe + DS.s(10),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: FlowLook.maxWidth),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(padding: DS.sym(h: 8), child: OnbProgressBar(count: _flow.length, index: _pos)),
                    SizedBox(height: DS.s(14)),
                    Row(children: [
                      OnbHeaderButton(tapKey: TaxiWizardKeys.back, icon: Icons.chevron_left_rounded, label: MaterialLocalizations.of(context).backButtonTooltip, onTap: _onBack),
                      SizedBox(width: DS.s(12)),
                      Expanded(child: _citySearch()),
                    ]),
                  ]),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: FlowLook.maxWidth),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: DS.insets(l: 14, r: 16, b: 10),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Expanded(child: Text(TaxiSetupStrings.osmCredit, style: FieldMessage.helperStyle)),
                      if (me != null) OnbHeaderButton(tapKey: const ValueKey('taxi_base_my_location'), icon: Icons.my_location_rounded, label: 'My location', onTap: recenterOnUser),
                    ]),
                  ),
                  const ToastDock(),
                  Container(
                    key: TaxiWizardKeys.baseCard,
                    padding: EdgeInsets.fromLTRB(DS.s(22), DS.s(20), DS.s(22), math.max(DS.s(24), bottomPad + DS.s(8))),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(DS.radius(OnbLook.sheetRadius))),
                      boxShadow: OnbLook.sheetShadow,
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Semantics(header: true, child: Text(TaxiSetupStrings.baseHeading, style: OnbLook.titleStyle(21))),
                      Padding(padding: DS.insets(t: 2, b: 10), child: Text(s.hint, style: OnbLook.subStyle)),
                      if (me != null)
                        Container(
                          key: _cardKeys[_Ring.base],
                          margin: EdgeInsets.only(bottom: DS.s(14)),
                          padding: DS.sym(h: 16, v: 13),
                          decoration: BoxDecoration(
                            color: ring ? Form3D.fillError : OnbLook.tint,
                            borderRadius: DS.circular(20),
                            border: Border.all(color: ring ? Form3D.error : Colors.transparent, width: DS.s(2)),
                          ),
                          child: Row(children: [
                            Expanded(
                              child: Text(s.place,
                                  key: TaxiWizardKeys.basePlace,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: s.district != null ? OnbLook.valueStyle : OnbLook.hintStyle),
                            ),
                            if (s.resolving) ...[
                              SizedBox(width: DS.s(8)),
                              SizedBox(width: DS.s(16), height: DS.s(16), child: CircularProgressIndicator(strokeWidth: DS.s(2.5), color: OnbLook.royal)),
                            ],
                          ]),
                        ),
                      Obx(() {
                        final saving = _ctrl.isSaving.value;
                        final disabled = saving || _isFinalizing || _isUploading || s.resolving;
                        return OnbPrimaryButton(
                            key: OnbBottom.buttonKey, label: _primaryLabel, onTap: disabled ? null : _handleNext, enabled: !disabled, loading: saving || _isFinalizing);
                      }),
                    ]),
                  ),
                ]),
              ),
            ),
            Positioned.fill(child: PinHowToHost(line: CreateStrings.howtoTaxi, tone: ListingTone.indigo)),
          ]),
        ),
      ),
    );
  }

  ({bool resolving, String? district, String place, String hint}) _baseState() {
    final resolving = isResolvingDistrict;
    final district = resolvedDistrictName;
    final city = resolvedCityName;
    final place = district != null
        ? [city, district].where((e) => e != null && e.isNotEmpty).toSet().join(', ')
        : resolving
            ? TaxiSetupStrings.detecting
            : TaxiSetupStrings.pinServed;
    final hint = userLocation == null
        ? TaxiSetupStrings.waitingGps
        : selectedLocation != null
            ? TaxiSetupStrings.pinnedHint
            : TaxiSetupStrings.pinHint;
    return (resolving: resolving, district: district, place: place, hint: hint);
  }

  Widget _baseMap(LatLng? me) => me == null
      ? ColoredBox(
          color: Form3D.fillOff,
          child: Center(child: Text(TaxiSetupStrings.gettingLocation, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, letterSpacing: 0))),
        )
      : RepaintBoundary(child: pinMap());

  Widget _citySearch() => StayCitySearchBar(
        label: _pickedPlace,
        clearLabel: TaxiSetupStrings.clearSearch,
        onTap: _searchPlace,
        onClear: _pickedPlace == null ? null : () => setState(() => _pickedPlace = null),
      );

  // Edit page base step: map, floating search and the confirm card.
  Widget _basePage() {
    final me = userLocation;
    final (:resolving, :district, :place, :hint) = _baseState();
    final ring = _ring == _Ring.base && district == null && !resolving;
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;
    return Stack(key: const ValueKey(TaxiWizardStep.base), children: [
      Positioned.fill(child: _baseMap(me)),
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        child: SafeArea(
          bottom: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FlowStepBar(tone: _tone, count: _flow.length, index: _pos),
            Padding(
              padding: DS.insets(l: 18, t: 10, r: 18),
              child: Row(children: [
                _backButton(),
                Gap.h(10),
                Expanded(child: _citySearch()),
              ]),
            ),
          ]),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: DS.insets(l: 12, r: 16, b: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: Text(TaxiSetupStrings.osmCredit, style: FieldMessage.helperStyle)),
              if (me != null) _roundButton(key: const ValueKey('taxi_base_my_location'), icon: Icons.my_location_rounded, label: 'My location', onTap: recenterOnUser),
            ]),
          ),
          const ToastDock(),
          Container(
            key: TaxiWizardKeys.baseCard,
            padding: DS.insets(t: 18).copyWith(bottom: bottomPad),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(DS.s(26))),
              boxShadow: DS.shadows(TaxiSetupKit.baseCardShadow),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: DS.insets(l: 20, r: 20),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(header: true, child: Text(TaxiSetupStrings.baseHeading, style: Ink3D.text(17, FontWeight.w700, Ink3D.title))),
              Padding(
                padding: DS.insets(t: 2, b: 12),
                child: Text(hint, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
              ),
              if (me != null)
                Container(
                  key: _cardKeys[_Ring.base],
                  padding: DS.insets(l: 14, t: 10, r: 14, b: 10),
                  decoration: BoxDecoration(
                    color: ring ? Form3D.fillError : _tone.tint,
                    borderRadius: DS.circular(16),
                    border: Border.all(color: ring ? Form3D.error : Colors.transparent, width: 1.5),
                  ),
                  child: Row(children: [
                    Expanded(
                      child: Text(place,
                          key: TaxiWizardKeys.basePlace,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Ink3D.text(14, FontWeight.w600, district != null ? Ink3D.title : Form3D.hint, letterSpacing: 0)),
                    ),
                    if (resolving) ...[
                      Gap.h(8),
                      SizedBox(width: DS.s(16), height: DS.s(16), child: CircularProgressIndicator(strokeWidth: DS.s(2.5), color: _tone.g2)),
                    ],
                  ]),
                ),
                ]),
              ),
              Obx(() {
                final saving = _ctrl.isSaving.value;
                final disabled = saving || _isFinalizing || _isUploading || resolving;
                return FlowCta(label: _primaryLabel, tone: _tone, onNext: disabled ? null : _handleNext, loading: saving || _isFinalizing);
              }),
            ]),
          ),
        ]),
      ),
    ]);
  }
}
