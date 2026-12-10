import '../../../config/error_messages.dart';
import '../../map_howto/pin_howto.dart';
import '../../outings/create/create_strings.dart';
import 'stay_page_header.dart';
import 'stay_page_look.dart';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter, SystemUiOverlayStyle;
import 'package:get/get.dart';
import 'package:animations/animations.dart';
import 'package:image_picker/image_picker.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;
import 'package:permission_handler/permission_handler.dart';
import '../../../config/app_constants.dart';
import '../../../config/app_routes.dart';
import '../../../config/app_tabs.dart';
import '../../../controllers/auth_controller.dart';
import '../../../controllers/plan_controller.dart';
import '../../../models/city_model.dart';
import '../../../screens/add_listing_location_mixin.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/concurrency.dart';
import '../../../utils/input_formatters.dart';
import '../../../utils/photo_upload/add_photo_sheet.dart';
import '../../../utils/photo_upload/app_photo_pick.dart';
import '../../../utils/photo_upload/photo_check.dart';
import '../../../widgets/photo_wait.dart';
import '../../../design/design.dart';
import '../../../design/extra/ext_stay_owner.dart';
import '../../../widgets/onboarding_closed_dialog.dart';
import '../../../widgets/photo_permission_dialog.dart';
import '../models/stay_owner_model.dart';
import '../models/stay_registration_type_model.dart';
import '../stay_registration_types_controller.dart';
import '../stay_types_controller.dart';
import '../../owner_core/data/owner_error_types.dart';
import '../../owner_core/money/phone_guard.dart';
import '../../owner_core/strings/owner_shared_strings.dart';
import '../../owner_core/onboarding/onboarding_exit.dart';
import '../../owner_core/plan/gate_keys.dart';
import '../../owner_core/plan/plan_bindings.dart';
import '../../owner_core/plan/plan_gate.dart';
import '../../owner_core/plan/plan_keys.dart';
import '../../stay_owner/stay_owner_deps.dart';
import '../../stay_owner/widgets/stay_widgets.dart';
import '../../stay_owner/strings/stay_gate_strings.dart';
import '../../stay_owner/strings/stay_setup_strings.dart';
import '../guest/stay_map_load_logic.dart';
import 'stay_onboarding_strings.dart';
import 'stay_onboarding_widgets.dart';
import 'stay_option_sets.dart';
import '../../owner_core/onboarding/owner_city_search.dart';
import 'stay_option_tiles.dart';
import 'stay_registration_validators.dart';
import 'stay_rooms_form.dart';
import 'stay_rules_form.dart';
import 'stay_setup_controller.dart';

class _PhotoEntry {
  final StayPhotoModel? remote;
  final File? local;
  const _PhotoEntry.remote(StayPhotoModel this.remote) : local = null;
  const _PhotoEntry.local(File this.local) : remote = null;
  const _PhotoEntry.replacing(StayPhotoModel this.remote, File this.local);

  bool get isReplace => remote != null && local != null;
}

typedef _PhotoJob = ({File file, String? replaceId, String? oldUrl});

class StayBasicDetailsScreen extends StatefulWidget {
  const StayBasicDetailsScreen({super.key, this.photosOnly = false, this.onboarding = false});

  final bool photosOnly;
  final bool onboarding;
  @override
  State<StayBasicDetailsScreen> createState() => _StayBasicDetailsScreenState();
}

class _StayBasicDetailsScreenState extends State<StayBasicDetailsScreen>
    with AddListingLocationMixin<StayBasicDetailsScreen>, TickerProviderStateMixin {
  int _prevStep = 0;
  final _ctrl = StaySetupController.ensure();
  final _nameCtrl = TextEditingController();
  final _nameFocusNode = FocusNode();
  final _descCtrl = TextEditingController();
  final _descFocus = FocusNode();
  final _types = StayTypesController.ensure();
  final _regTypes = StayRegistrationTypesController.ensure();
  final _regNumCtrl = TextEditingController();
  final _regNumFocus = FocusNode();
  final _regOtherCtrl = TextEditingController();
  final _regOtherFocus = FocusNode();
  final _gstinCtrl = TextEditingController();
  final _gstinFocus = FocusNode();
  final _landmarkCtrl = TextEditingController();
  final _landmarkFocus = FocusNode();
  late final _landmarkAuto = AutoFilledText(_landmarkCtrl);

  String? _stayTypeId;
  String? _regTypeId;
  bool _clearGstin = false;
  bool _showRegRequired = false;
  String? _serverTypeError;
  String? _serverOtherError;
  String? _serverNumberError;
  String? _serverGstinError;
  final Set<String> _facilities = {};
  final List<_PhotoEntry> _photos = [];
  final List<String> _removedPhotoIds = [];
  final Set<String> _sentPaths = {};
  bool _dirty = false;
  bool _isUploading = false;
  bool _askingRetry = false;
  bool _isFinalizing = false;
  Set<int> _uploadDone = {};
  int _uploadTotal = 0;
  double _uploadProgress = 0.0;
  int _step = 0;
  // Onboarding splits stage 0 (About / Registration) and stage 1 (Pin / Address) into two pages each.
  int _sub = 0;
  bool _photosOnly = false;
  String? _photoError;
  late final StayRoomsFormController _rooms = StayRoomsFormController(onboarding: true, ctrl: _ctrl);
  final _rules = StayRulesFormController();
  String? _savedBasicKey;
  String? _savedRoomsKey;
  String? _savedRulesKey;
  bool _submitting = false;
  String? _pickedPlace;
  bool _autoResolveTried = false;
  LatLng? _resolvedPin;

  @override
  int? get addressMaxLength => 500;

  @override
  void onPinChanged({bool manual = true}) {
    if (!mounted || _step != 1) return;
    if (!manual && (_autoResolveTried || isResolvingDistrict || selectedDistrictId != null)) return;
    _autoResolveTried = true;
    _resolveCurrentPin();
  }

  @override
  void onPinRefused() => setState(() => _pickedPlace = null);

  void _resolveCurrentPin() {
    _resolvedPin = selectedLocation;
    resolveAddressIfNeeded();
  }

  @override
  Widget? get mapOverlay => StayCitySearchBar(
        label: _pickedPlace,
        clearLabel: StayOnboardingStrings.clearSearch,
        onTap: _searchPlace,
        onClear: () {
          setState(() => _pickedPlace = null);
          final me = userLocation;
          if (me != null) moveMapTo(me, zoom: pinOpenZoom!);
        },
      );

  Future<void> _searchPlace() async {
    FocusScope.of(context).unfocus();
    final hit = await StayCitySearchSheet.pickPoint(context, allow: (c) => canListPlace(LatLng(c.latitude, c.longitude), c.stateName));
    if (hit == null || !mounted || !pinPlace(LatLng(hit.latitude, hit.longitude))) return;
    setState(() => _pickedPlace = hit.name);
  }

  double _zoomForKm(double km) => StayMapRules.zoomForRadius(
      km, pinnedOrLiveLocation?.latitude ?? AppConstants.fallbackLat, MediaQuery.sizeOf(context).width);

  @override
  double? get pinOpenZoom => _zoomForKm(1);

  @override
  double? get pinMinZoom => _zoomForKm(5);

  @override
  bool get keepTypedAddress => true;

  @override
  void onAddressResolved(List<String> parts) {
    for (final p in parts) {
      if (p.length < 2 || int.tryParse(p) != null) continue;
      _landmarkAuto.fill(p.length > 120 ? p.substring(0, 120).trim() : p);
      return;
    }
  }

  String get _landmark => _landmarkCtrl.text.trim();

  String? get _landmarkError {
    if (_landmark.isEmpty) return StayOnboardingStrings.landmarkRequired;
    if (_landmark.length < 2) return StayOnboardingStrings.landmarkLength;
    return PhoneGuard.hasPhone(_landmark) ? OwnerSharedStrings.noPhone : null;
  }

  bool _landmarkValid() {
    final error = _landmarkError;
    if (error == null) return true;
    AppToast.error(error);
    _landmarkFocus.requestFocus();
    return false;
  }

  void _onLandmarkChanged() {
    if (mounted) setState(() {});
  }

  void _enterLocationStep() {
    _autoResolveTried = false;
    final pin = selectedLocation;
    if (pin == null || isResolvingDistrict) return;
    if (selectedDistrictId != null && pin == _resolvedPin) return;
    _autoResolveTried = true;
    _resolveCurrentPin();
  }

  bool get _onboarding => widget.onboarding;
  int get _lastStep => _onboarding ? 4 : 2;
  bool get _busy => _isUploading || _isFinalizing || _submitting || _ctrl.isSaving.value;

  static void _planTick() {
    if (Get.isRegistered<PlanController>()) Get.find<PlanController>().myPlan.value;
  }

  int get _maxPhotos {
    if (_onboarding) return PlanKeys.freeSeed[PlanKey.photos]!;
    final m = _ctrl.stay.value?.meter('Photos')?.limit;
    if (m != null && m > 0) return m;
    if (!PlanGate.loaded) return PlanKeys.plusSeed[PlanKey.photos] ?? PlanGate.limit(PlanKey.photos);
    return PlanGate.limit(PlanKey.photos);
  }
  ListingTone get _tone => ListingTone.indigo;

  static const _pageCount = 7;

  int get _page => !_onboarding
      ? _step
      : switch (_step) {
          0 => _sub,
          1 => 2 + _sub,
          _ => _step + 2,
        };

  bool get _onMapPage => _onboarding && _step == 1 && _sub == 0;

  LocationStepStyle get _locationStyle => LocationStepStyle(
        circleColorHex: DesignHex.of(ListingTone.indigo.g2),
        userDotColorHex: SetupKit.userDotHex,
        accentColor: DesignColors.primary,
        addressSpinnerColor: DesignColors.primary,
        addressPrefixIcon: Icons.festival_rounded,
        pinStepTitle: 'Pin Your Location *',
        pinHintNoun: 'stay',
        tone: ListingTone.indigo,
      );

  bool get _hasChanges =>
      _dirty ||
      (!_photosOnly && _step > 0) ||
      (_onboarding && (_rooms.changedSince(_savedRoomsKey) || _rules.changedSince(_savedRulesKey)));

  @override
  void initState() {
    super.initState();
    // Reached from /stay-setup before MainScreen: the plan must exist before its limits are read.
    if (!widget.onboarding) PlanBindings.ensure();
    initLocationTracking(
      style: _locationStyle,
      onLocationStale: _handleLocationStale,
      onOnboardingClosed: _onResolveOnboardingClosed,
      onboardingGrandfathered: _onboardingGrandfathered,
    );
    _types.ensureLoaded();
    _regTypes.ensureLoaded();
    final args = _onboarding ? null : Get.arguments;
    if (widget.photosOnly || (args is Map && args['section'] == 'photos')) {
      _photosOnly = true;
      _step = 2;
    } else if (args is Map && args['section'] == 'location') {
      _step = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _step == 1) _enterLocationStep();
      });
    }
    final s = _ctrl.stay.value;
    if (s != null) {
      _nameCtrl.text = s.name ?? '';
      _descCtrl.text = s.description ?? '';
      _stayTypeId = s.stayTypeId;
      _regTypeId = s.registrationTypeId;
      _regOtherCtrl.text = s.registrationOtherName ?? '';
      _facilities.addAll(s.facilities);
      _photos.addAll(s.photos.map(_PhotoEntry.remote));
      final lat = s.latitude, lng = s.longitude;
      if (lat != null && lng != null) prefillLocation(LatLng(lat, lng), s.address);
      _landmarkCtrl.text = s.landmark ?? '';
    }
    _landmarkCtrl.addListener(_onLandmarkChanged);
    if (_onboarding) {
      _rooms.seed(s);
      _rules.seed(s);
      if (s != null && s.roomsDone) _savedRoomsKey = _rooms.key;
      if (s != null && s.rulesDone) _savedRulesKey = _rules.key;
      if (s != null && s.isDraft && s.step1Done) {
        _step = s.rooms.length >= StayRoomsFormController.onboardingMin ? 4 : 3;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) resolveAddressIfNeeded();
        });
      }
      _prevStep = _page;
    }
    _nameCtrl.addListener(_markDirty);
    _descCtrl.addListener(_markDirty);
    _regNumCtrl.addListener(_markDirty);
    _regOtherCtrl.addListener(_markDirty);
    _gstinCtrl.addListener(_markDirty);
  }

  @override
  void dispose() {
    disposeLocationTracking();
    _rooms.dispose();
    _rules.dispose();
    _nameCtrl.dispose();
    _nameFocusNode.dispose();
    _descCtrl.dispose();
    _descFocus.dispose();
    _regNumCtrl.dispose();
    _regNumFocus.dispose();
    _regOtherCtrl.dispose();
    _regOtherFocus.dispose();
    _gstinCtrl.dispose();
    _gstinFocus.dispose();
    _landmarkCtrl.dispose();
    _landmarkFocus.dispose();
    super.dispose();
  }

  void _markDirty() => _dirty = true;

  StayRegistrationTypeModel? get _selectedRegType {
    for (final t in _regTypes.types) {
      if (t.id == _regTypeId) return t;
    }
    return null;
  }

  bool get _regTypeChanged => _regTypeId != _ctrl.stay.value?.registrationTypeId;

  bool get _hasStoredNumber => (_ctrl.stay.value?.hasRegistrationNumber ?? false) && !_regTypeChanged;

  String? get _numberError {
    final type = _selectedRegType;
    final raw = _regNumCtrl.text;
    if (type == null || raw.trim().isEmpty) return null;
    final n = StayRegistrationValidators.normalizeForType(type.code, raw);
    return StayRegistrationValidators.isValidForType(type.code, n)
        ? null
        : StayRegistrationValidators.messageForType(type.code);
  }

  String? get _gstinError {
    final raw = _gstinCtrl.text;
    if (raw.trim().isEmpty) return null;
    return StayRegistrationValidators.isValidGstin(StayRegistrationValidators.normalizeGstin(raw))
        ? null
        : StayRegistrationValidators.gstinInvalidMessage;
  }

  String? get _typeFieldError =>
      (_showRegRequired && _selectedRegType == null ? StayRegistrationValidators.typeRequiredMessage : null) ??
      _serverTypeError;

  String? get _otherNameFieldError =>
      (_showRegRequired ? StayRegistrationValidators.otherNameError(_regOtherCtrl.text) : null) ?? _serverOtherError;

  String? get _numberFieldError {
    if (_regNumCtrl.text.trim().isEmpty) {
      if (_showRegRequired && !_hasStoredNumber) return StayRegistrationValidators.numberRequiredMessage;
      return _serverNumberError;
    }
    return _numberError ?? _serverNumberError;
  }

  String? get _gstinFieldError => _gstinError ?? _serverGstinError;

  String? get _typesUnavailableMessage {
    if (_regTypes.types.isNotEmpty) return null;
    return _regTypes.isLoading.value
        ? StayRegistrationValidators.typesLoadingMessage
        : StayRegistrationValidators.typesNotLoadedMessage;
  }

  String? _validateRegistration() {
    final unavailable = _typesUnavailableMessage;
    if (unavailable != null) return unavailable;
    final type = _selectedRegType;
    if (type == null) return _typeFieldError ?? StayRegistrationValidators.typeRequiredMessage;
    if (_serverTypeError != null) return _serverTypeError;
    if (type.requiresOtherName) {
      final err = _otherNameFieldError;
      if (err != null) {
        _regOtherFocus.requestFocus();
        return err;
      }
    }
    final numberErr = _numberFieldError;
    if (numberErr != null) {
      _regNumFocus.requestFocus();
      return numberErr;
    }
    final gstinErr = _gstinFieldError;
    if (gstinErr != null) {
      _gstinFocus.requestFocus();
      return gstinErr;
    }
    return null;
  }

  void _showServerRegistrationError() {
    final msg = _ctrl.lastErrorMessage;
    FocusNode? focus;
    if (StayRegistrationValidators.typeServerMessages.contains(msg)) {
      _serverTypeError = msg;
      _regTypes.load();
    } else if (StayRegistrationValidators.otherNameServerMessages.contains(msg)) {
      _serverOtherError = msg;
      focus = _regOtherFocus;
    } else if (StayRegistrationValidators.numberServerMessages.contains(msg)) {
      _serverNumberError = msg;
      focus = _regNumFocus;
    } else if (StayRegistrationValidators.gstinServerMessages.contains(msg)) {
      _serverGstinError = msg;
      focus = _gstinFocus;
    } else if (_ctrl.lastErrorType != 'StayRegistrationRequired') {
      return;
    }
    _leaveMap();
    setState(() {
      _step = 0;
      _sub = 1;
    });
    if (focus != null) {
      final f = focus;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) f.requestFocus();
      });
    }
  }

  bool _onboardingGrandfathered(DistrictModel d) {
    final s = _ctrl.stay.value;
    return s != null && s.everApproved && s.districtId == d.id;
  }

  void _onResolveOnboardingClosed() {
    if (_step < 1 || (_onboarding && _step > 2)) return;
    _showOnboardingClosed();
  }

  void _showOnboardingClosed({String? errorType, String? serverMessage}) {
    if (!mounted) return;
    final s = _ctrl.stay.value;
    final canCorrect = (s == null || s.isDraft) && OnboardingExit.canCorrectRole;
    OnboardingClosedDialog.show(context,
        body: StaySetupStrings.notOpenBodyFor(errorType, serverMessage),
        onChangeRole: canCorrect ? () => OnboardingExit.openRoleCorrection(hasDraft: s != null) : null);
  }

  void _handleLocationStale() {
    if (!mounted || _step < 1) return;
    if (_onboarding && _step > 2) return;
    if (_step != 1 || _sub != 0) {
      setState(() {
        _step = 1;
        _sub = 0;
      });
    }
    AppToast.info('Your location may have changed — please recheck your pin.');
  }

  void _confirmDiscard() {
    showDialog(
      context: context,
      builder: (_) => StayConfirmDialog(
        title: 'Discard changes?',
        body: 'Unsaved changes will be lost.',
        cancelLabel: 'Keep Editing',
        confirmLabel: 'Discard',
        destructive: true,
        art: ListingArt.clipboard,
        onCancel: () => Navigator.pop(context),
        onConfirm: () {
          Navigator.pop(context);
          Get.back();
        },
      ),
    );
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
    if (_photos.length >= _maxPhotos) return;
    final source = await AddPhotoSheet.show(context);
    if (source == null) return;

    if (source == ImageSource.camera) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (status.isPermanentlyDenied && mounted) _showPermissionDeniedDialog('Camera');
        return;
      }
      final shot = await AppPhotoPick.pickOne(source, onFailed: _pickFailed);
      if (shot != null && mounted && await _acceptPhoto(File(shot.path))) {
        setState(() => _photos.add(_PhotoEntry.local(File(shot.path))));
        _dirty = true;
      }
    } else {
      final remaining = _maxPhotos - _photos.length;
      final picked = await AppPhotoPick.pickGallery(remaining, onFailed: _pickFailed);
      if (picked.isNotEmpty && mounted) {
        final allowed = <_PhotoEntry>[];
        for (final f in picked.take(remaining)) {
          if (await _acceptPhoto(File(f.path))) allowed.add(_PhotoEntry.local(File(f.path)));
        }
        if (!mounted) return;
        setState(() => _photos.addAll(allowed));
        _dirty = true;
        if (allowed.length < picked.length) {
          AppToast.warning('Only $remaining more photo${remaining == 1 ? '' : 's'} allowed. Extra photos were removed.');
        }
      }
    }
  }

  static void _pickFailed() => AppToast.error(StaySetupStrings.photoPickFailed);

  Future<bool> _acceptPhoto(File f) async {
    switch (await AppPhotoPick.accept(f)) {
      case PhotoReject.wrongType:
        if (mounted) setState(() => _photoError = StaySetupStrings.photoWrongType);
        return false;
      case PhotoReject.tooLarge:
        AppToast.error(StaySetupStrings.photoTooLarge);
        return false;
      case null:
        break;
    }
    if (_photoError != null && mounted) setState(() => _photoError = null);
    return true;
  }

  Future<void> _changePhoto(int i) async {
    final entry = _photos[i];
    final current = entry.remote;
    if (current == null && !_isRefused(entry)) return;
    final source = await AddPhotoSheet.show(context, title: StaySetupStrings.changePhotoTitle);
    if (source == null) return;
    if (source == ImageSource.camera) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (status.isPermanentlyDenied && mounted) _showPermissionDeniedDialog('Camera');
        return;
      }
    }
    final shot = await AppPhotoPick.pickOne(source, onFailed: _pickFailed);
    if (shot == null || !mounted) return;
    final file = File(shot.path);
    if (!await _acceptPhoto(file) || !mounted) return;
    if (i >= _photos.length || !identical(_photos[i], entry)) return;
    setState(() => _photos[i] = current == null ? _PhotoEntry.local(file) : _PhotoEntry.replacing(current, file));
    _dirty = true;
  }

  bool _isRefused(_PhotoEntry p) => p.local != null && _ctrl.refusedPaths.contains(p.local!.path);

  void _removePhoto(int i) {
    final remote = _photos[i].remote;
    // Taking off a refused replacement keeps the picture the server still has.
    if (remote != null && _isRefused(_photos[i])) {
      setState(() => _photos[i] = _PhotoEntry.remote(remote));
      return;
    }
    if (remote != null) _removedPhotoIds.add(remote.id);
    setState(() => _photos.removeAt(i));
    _dirty = true;
  }

  void _leaveMap() {
    if (_step == 1 && (!_onboarding || _sub == 0)) setLocationStepActive(false);
  }

  bool _aboutValid() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      AppToast.error('Please enter your stay name');
      _nameFocusNode.requestFocus();
      return false;
    }
    if (name.length < 2) {
      AppToast.error('Stay name must be 2 to 80 characters');
      _nameFocusNode.requestFocus();
      return false;
    }
    if (_stayTypeId == null) {
      AppToast.error('Please select a stay type');
      return false;
    }
    return true;
  }

  void _handleOnboardingNext() {
    if (_step == 0 && _sub == 0) {
      if (!_aboutValid()) return;
      FocusScope.of(context).unfocus();
      setState(() => _sub = 1);
      return;
    }
    if (_step == 0) {
      setState(() => _showRegRequired = true);
      // The Registration page shows every error inline; a top toast would cover the header back.
      if (_validateRegistration() != null) return;
      FocusScope.of(context).unfocus();
      setState(() {
        _step = 1;
        _sub = 0;
      });
      _enterLocationStep();
      return;
    }
    if (_step == 1 && _sub == 0) {
      if (pinnedOrLiveLocation == null) {
        AppToast.error('Waiting for GPS location. Please enable location and try again.');
        return;
      }
      snapLocationToUserIfUnset();
      if (selectedDistrictId == null) {
        AppToast.error('Please select a district to continue');
        return;
      }
      setLocationStepActive(false);
      setState(() => _sub = 1);
      return;
    }
    if (_step == 1) {
      if (selectedDistrictId == null) {
        AppToast.error('Please select a district to continue');
        return;
      }
      if (!_landmarkValid()) return;
      if (!hasAddressText) {
        AppToast.error('Address is required');
        focusAddressField();
        return;
      }
      FocusScope.of(context).unfocus();
      setState(() => _step = 2);
      return;
    }
    if (_step == 2 && _photos.isEmpty) {
      AppToast.error('Please add at least 1 photo of your stay');
      return;
    }
    if (_step == 2) {
      _save();
    } else if (_step == 3) {
      _roomsPrimary();
    } else {
      _submit();
    }
  }

  void _handleNext() {
    if (_onboarding) {
      _handleOnboardingNext();
      return;
    }
    if (_step == 0) {
      final name = _nameCtrl.text.trim();
      if (name.isEmpty) {
        AppToast.error('Please enter your stay name');
        _nameFocusNode.requestFocus();
        return;
      }
      if (name.length < 2) {
        AppToast.error('Stay name must be 2 to 80 characters');
        _nameFocusNode.requestFocus();
        return;
      }
      if (_stayTypeId == null) {
        AppToast.error('Please select a stay type');
        return;
      }
      setState(() => _showRegRequired = true);
      final regError = _validateRegistration();
      if (regError != null) {
        AppToast.error(regError);
        return;
      }
    }
    if (_step == 1) {
      if (pinnedOrLiveLocation == null) {
        AppToast.error('Waiting for GPS location. Please enable location and try again.');
        return;
      }
      snapLocationToUserIfUnset();
      if (selectedDistrictId == null) {
        AppToast.error('Please select a district to continue');
        return;
      }
      if (!_landmarkValid()) return;
      if (!hasAddressText) {
        AppToast.error('Address is required');
        focusAddressField();
        return;
      }
      setLocationStepActive(false);
    }
    if (_step == 2 && _photos.isEmpty) {
      AppToast.error('Please add at least 1 photo of your stay');
      return;
    }
    if (_step < 2) {
      setState(() => _step++);
      if (_step == 1) _enterLocationStep();
    } else if (_step == 2) {
      _save();
    } else if (_step == 3) {
      _roomsPrimary();
    } else {
      _submit();
    }
  }

  Future<void> _afterLateLock() async {
    if (_ctrl.lastErrorType != 'StayStepLocked') return;
    await _ctrl.load();
    if (!mounted) return;
    final s = _ctrl.stay.value;
    if (s == null || !s.step1Done) {
      setState(() => _step = 2);
    } else if (!s.roomsDone) {
      setState(() => _step = 3);
    }
  }

  void _roomsPrimary() {
    switch (_rooms.action) {
      case StayRoomsAction.add:
        _rooms.openForm();
      case StayRoomsAction.save:
        FocusScope.of(context).unfocus();
        _rooms.commitForm();
      case StayRoomsAction.next:
        _saveRoomsPage();
    }
  }

  Future<void> _saveRoomsPage() async {
    if (_busy || !_rooms.validate()) return;
    if (_rooms.key != _savedRoomsKey) {
      final ok = await _ctrl.saveRooms(_rooms.payload());
      if (!mounted) return;
      if (!ok) {
        if (_ctrl.lastErrorType == 'PlanRoomTypeLimit') {
          final limit = _ctrl.lastErrorData['limit'];
          AppToast.info(limit is int
              ? 'You can add up to $limit room ${limit == 1 ? 'type' : 'types'}.'
              : (_ctrl.lastErrorMessage ?? StayRoomsFormController.onboardingLimit));
        } else {
          await _afterLateLock();
        }
        return;
      }
      _rooms.seed(_ctrl.stay.value);
      _savedRoomsKey = _rooms.key;
    }
    setState(() => _step = 4);
  }

  Future<void> _submit() async {
    if (_busy) return;
    final err = _rules.validate();
    if (err != null) {
      AppToast.error(err);
      return;
    }
    final s = _ctrl.stay.value;
    if (s != null && !s.registrationDone) {
      AppToast.warning('Add your registration details.');
      setState(() {
        _showRegRequired = true;
        _step = 0;
        _sub = 1;
      });
      return;
    }
    setState(() => _submitting = true);
    try {
      if (_rules.key != _savedRulesKey) {
        final ok = await _ctrl.saveRules(_rules.payload());
        if (!mounted) return;
        if (!ok) {
          await _afterLateLock();
          return;
        }
        _savedRulesKey = _rules.key;
      }
      final ok = await _ctrl.submit();
      if (!mounted) return;
      final auth = Get.find<AuthController>();
      if (!ok) {
        final type = _ctrl.lastErrorType;
        if (type == 'OnboardingClosed' || type == 'StayOutsideDistrict') {
          _showOnboardingClosed(errorType: type, serverMessage: _ctrl.lastErrorMessage);
          return;
        } else if (type == 'StayRegistrationRequired') {
          _showServerRegistrationError();
          return;
        } else if (type == 'StayLocked') {
          // A retry after a lost Submit response: the stay is already under review.
          final loaded = await _ctrl.load();
          if (!mounted || !loaded || !(_ctrl.stay.value?.isPendingReview ?? false)) return;
          await auth.refreshProfile();
          if (!mounted) return;
        } else {
          await _afterLateLock();
          return;
        }
      }
      AppToast.success(StaySetupStrings.submittedToast);
      if (_ctrl.mainBelow) {
        StayOwnerDeps.refreshHome().ignore();
        Get.until((r) => r.settings.name == AppRoutes.main);
        auth.switchToTab(AppTabs.home);
        return;
      }
      Get.offAllNamed(AppRoutes.main);
      WidgetsBinding.instance.addPostFrameCallback((_) => auth.switchToTab(AppTabs.home));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_photosOnly && _ctrl.stay.value != null) {
      await _finishPhotos();
      return;
    }
    final pin = pinnedOrLiveLocation;
    final districtId = selectedDistrictId;
    if (pin == null || districtId == null) {
      AppToast.error('Please pin your location on the map');
      return;
    }
    final desc = _descCtrl.text.trim();
    final regType = _selectedRegType;
    if (regType == null) {
      if (!_onboarding) AppToast.error(_typesUnavailableMessage ?? StayRegistrationValidators.typeRequiredMessage);
      setState(() {
        _showRegRequired = true;
        _step = 0;
        _sub = 1;
      });
      return;
    }
    final regNumber = _regNumCtrl.text.trim();
    final gstin = _gstinCtrl.text.trim();
    final body = <String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'stayTypeId': _stayTypeId,
      'registrationTypeId': regType.id,
      'registrationOtherName':
          regType.requiresOtherName ? StayRegistrationValidators.normalizeOtherName(_regOtherCtrl.text) : null,
      'registrationNumber':
          regNumber.isEmpty ? null : StayRegistrationValidators.normalizeForType(regType.code, regNumber),
      'gstin': gstin.isNotEmpty
          ? StayRegistrationValidators.normalizeGstin(gstin)
          : (_clearGstin ? '' : null),
      'facilities': StayOptionSets.facilities.map((o) => o.value).where(_facilities.contains).toList(),
      'description': desc.isNotEmpty ? desc : null,
      'latitude': pin.latitude,
      'longitude': pin.longitude,
      'address': trimmedAddress,
      'landmark': _landmark.isEmpty ? null : _landmark,
      'districtId': districtId,
      'cityId': resolvedCityId,
    };
    final bodyKey = body.toString();
    if (_onboarding &&
        bodyKey == _savedBasicKey &&
        _removedPhotoIds.isEmpty &&
        _photos.every((p) => p.local == null) &&
        (_ctrl.stay.value?.step1Done ?? false)) {
      _dirty = false;
      setState(() => _step = 3);
      return;
    }
    final ok = await _ctrl.saveBasic(body);
    if (!mounted) return;
    if (ok) _savedBasicKey = bodyKey;
    if (!ok) {
      if (_ctrl.lastErrorType == 'OnboardingClosed' || _ctrl.lastErrorType == 'StayOutsideDistrict') {
        setState(() {
          _step = 1;
          _sub = 0;
        });
        _showOnboardingClosed(errorType: _ctrl.lastErrorType, serverMessage: _ctrl.lastErrorMessage);
        return;
      }
      if (_ctrl.lastErrorType == OwnerErrorTypes.phoneNotAllowed) {
        setState(() {
          _step = 0;
          _sub = 0;
        });
        return;
      }
      _showServerRegistrationError();
      return;
    }
    await _finishPhotos();
  }

  Future<void> _finishPhotos() async {
    if (_photos.any(_isRefused)) {
      AppToast.error(PhotoCheck.rejected);
      return;
    }
    setState(() => _isFinalizing = true);
    final failedIds = <String>[];
    for (final id in _removedPhotoIds) {
      if (!await _ctrl.deletePhoto(id) && _ctrl.lastNetwork) failedIds.add(id);
    }
    _removedPhotoIds
      ..clear()
      ..addAll(failedIds);
    if (mounted) setState(() => _isFinalizing = false);
    if (failedIds.isNotEmpty || !mounted) return;

    final jobs = <_PhotoJob>[
      for (final p in _photos)
        if (p.local != null && !_sentPaths.contains(p.local!.path))
          (file: p.local!, replaceId: p.remote?.id, oldUrl: p.remote?.url),
    ];
    final failed = jobs.isNotEmpty && mounted ? await _uploadAll(jobs) : const <_PhotoJob>[];
    for (final j in jobs) {
      if (failed.contains(j)) continue;
      _sentPaths.add(j.file.path);
      final old = j.oldUrl;
      if (j.replaceId != null && old != null) {
        CachedNetworkImage.evictFromCache(old).catchError((_) => false);
      }
    }

    if (mounted) setState(() => _isFinalizing = true);
    final loaded = await _ctrl.load();
    if (!mounted) return;
    final serverPhotos = loaded ? _ctrl.stay.value?.photos : null;
    if (failed.isNotEmpty || (serverPhotos != null && serverPhotos.isEmpty)) {
      final kept = serverPhotos != null
          ? serverPhotos.map(_PhotoEntry.remote).toList()
          : [for (final p in _photos) if (p.remote != null) _PhotoEntry.remote(p.remote!)];
      final added = <_PhotoEntry>[];
      final full = serverPhotos != null && serverPhotos.length >= _maxPhotos;
      for (final j in failed) {
        final id = j.replaceId;
        if (id == null) {
          if (!full) added.add(_PhotoEntry.local(j.file));
          continue;
        }
        final at = kept.indexWhere((e) => e.remote?.id == id);
        if (at >= 0) kept[at] = _PhotoEntry.replacing(kept[at].remote!, j.file);
      }
      setState(() {
        _isFinalizing = false;
        _photos
          ..clear()
          ..addAll(kept)
          ..addAll(added);
        if (serverPhotos != null) _sentPaths.clear();
      });
      if (failed.isEmpty) AppToast.error('Please add at least 1 photo of your stay');
      return;
    }
    if (_onboarding) {
      if (serverPhotos == null) {
        setState(() => _isFinalizing = false);
        return;
      }
      setState(() {
        _isFinalizing = false;
        _photos
          ..clear()
          ..addAll(serverPhotos.map(_PhotoEntry.remote));
        _sentPaths.clear();
        _dirty = false;
        _step = 3;
      });
      return;
    }
    setState(() => _isFinalizing = false);
    Get.back();
    AppToast.success('Basic details saved');
  }

  Future<List<_PhotoJob>> _uploadAll(List<_PhotoJob> files) async {
    setState(() {
      _isUploading = true;
      _uploadTotal = files.length;
      _uploadDone = {};
      _uploadProgress = 0.0;
    });
    final progresses = List<double>.filled(files.length, 0.0);
    final results = List<bool>.filled(files.length, false);
    _ctrl.uploadFailure = null;

    Future<void> uploadOne(int i) async {
      void onProgress(int sent, int total) {
        if (!mounted) return;
        progresses[i] = total > 0 ? sent / total : 0.0;
        setState(() => _uploadProgress = progresses.fold(0.0, (a, b) => a + b) / files.length);
      }

      final job = files[i];
      final id = job.replaceId;
      final ok = id != null
          ? await _ctrl.replacePhoto(id, job.file.path, onProgress: onProgress)
          : await _ctrl.uploadPhoto(job.file.path, onProgress: onProgress);
      results[i] = ok;
      if (ok && mounted) setState(() => _uploadDone.add(i));
    }

    await runIndexedWithLimit(files.length, uploadOne);
    var failed = [for (var i = 0; i < results.length; i++) if (!results[i]) i];
    bool refused(int i) => _ctrl.refusedPaths.contains(files[i].file.path);
    final again = [for (final i in failed) if (!refused(i)) i];

    final failure = _ctrl.uploadFailure;
    final canRetry = failure == null || (failure.kind == ErrorKind.refused ? failure.status >= 500 : failure.kind != ErrorKind.signedOut);
    if (again.isNotEmpty && canRetry && mounted) {
      setState(() => _askingRetry = true);
      final retry = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => StayConfirmDialog(
          title: 'Upload Failed',
          body: '${again.length} photo${again.length > 1 ? 's' : ''} could not be uploaded. Retry?',
          cancelLabel: 'Skip',
          confirmLabel: 'Retry',
          art: ListingArt.camera,
          onCancel: () => Navigator.pop(context, false),
          onConfirm: () => Navigator.pop(context, true),
        ),
      );
      if (mounted) setState(() => _askingRetry = false);
      if (retry == true && mounted) {
        final retryList = again;
        _ctrl.uploadFailure = null;
        await runIndexedWithLimit(retryList.length, (j) => uploadOne(retryList[j]));
        failed = [for (var i = 0; i < results.length; i++) if (!results[i]) i];
      }
    }

    if (mounted) setState(() => _isUploading = false);
    if (failed.any(refused) && mounted) {
      AppToast.error(PhotoCheck.rejected);
    } else if (failed.isNotEmpty && mounted) {
      if (_ctrl.lastErrorType == OwnerErrorTypes.planPhotoLimit && _onboarding) {
        AppToast.info('You can add up to $_maxPhotos photos.');
      } else if (_ctrl.lastErrorType == OwnerErrorTypes.planPhotoLimit) {
        await _ctrl.showLimitRefusal(context, StayGateStrings.photoGate);
      } else {
        final last = _ctrl.uploadFailure;
        if (last != null) {
          ErrorMessages.show(last, fallback: StaySetupStrings.photoUploadFailed);
        } else {
          AppToast.error(_ctrl.lastNetwork ? StaySetupStrings.noConnection : StaySetupStrings.photoUploadFailed);
        }
      }
    }
    return [for (final i in failed) files[i]];
  }

  void _goBackPage() {
    _leaveMap();
    if (_onboarding && _sub == 1 && _step <= 1) {
      FocusScope.of(context).unfocus();
      setState(() => _sub = 0);
      if (_step == 1) _enterLocationStep();
      return;
    }
    setState(() {
      _step--;
      if (_onboarding && _step <= 1) _sub = 1;
    });
  }

  void _handleBack() {
    if (_onboarding) {
      if (_busy) return;
      if (_step > 0 || _sub > 0) {
        _goBackPage();
        return;
      }
      if (!_ctrl.mainBelow) {
        final s = _ctrl.stay.value;
        OnboardingExit.onBackFromFirstPage(isDraft: s == null || s.isDraft, hasDraft: s != null);
        return;
      }
    }
    if (_hasChanges) {
      _confirmDiscard();
    } else {
      Get.back();
    }
  }

  bool get _gatedFirstPage => _onboarding && _step == 0 && _sub == 0 && !_ctrl.mainBelow;

  void _openMenu() {
    final s = _ctrl.stay.value;
    OnboardingExit.openMenu(context, isDraft: s == null || s.isDraft, hasDraft: s != null);
  }

  String get _title => !_onboarding || _step < 3 ? 'Basic Details' : (_step == 3 ? 'Rooms' : 'Rules');

  String get _primaryLabel => switch (_step) {
        0 => 'Next: Location',
        1 => 'Next: Photos',
        2 => _onboarding ? 'Next: Rooms' : 'Save',
        3 => switch (_rooms.action) {
            StayRoomsAction.add => StayRoomsFormController.addLabel,
            StayRoomsAction.save => StayRoomsFormController.saveLabel,
            StayRoomsAction.next => 'Next: Rules',
          },
        _ => StaySetupStrings.submit,
      };

  Widget _pageScroll(int step, Widget child) => SingleChildScrollView(
        key: ValueKey(step),
        padding: EdgeInsets.only(bottom: DS.s(24)),
        child: child,
      );

  Widget _editPage() => switch (_step) {
        0 => _detailsStep(),
        1 => _pageScroll(1, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_editPinCard(), ..._editAddressCards()])),
        2 => Obx(key: const ValueKey(2), () => _photosStep()),
        3 => _pageScroll(3, StayRoomsForm(controller: _rooms, tone: _tone)),
        _ => _pageScroll(4, StayRulesForm(controller: _rules, tone: _tone)),
      };

  StayBusy _savingBusy() => switch (_step) {
        3 => const StayBusy(message: 'Saving rooms...', art: SetupAssets.bed),
        4 => const StayBusy(message: 'Submitting...', art: SetupAssets.key),
        _ => const StayBusy(message: 'Saving your stay...'),
      };

  @override
  Widget build(BuildContext context) {
    final reverse = _page < _prevStep;
    _prevStep = _page;
    final overall = _uploadProgress.clamp(0.0, 1.0);
    final percent = (overall * 100).toInt();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _busy || PinHowTo.isOpen) return;
        _handleBack();
      },
      child: Stack(children: [
        if (_onboarding) _onboardingScaffold() else Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: DesignColors.scaffold,
          body: StayPageBg(child: KeyboardShield(child: Column(children: [
            StayPageHeader(
              title: _title,
              subtitle: _onboarding ? 'Step ${_step + 1} of 5' : 'Step 1 of 3',
              onBack: _isUploading ? null : _handleBack,
              leadingIcon: _gatedFirstPage ? Icons.more_vert_rounded : null,
              onLeading: _gatedFirstPage ? _openMenu : null,
              leadingSemantics: _gatedFirstPage ? StaySetupStrings.menuLabel : null,
            ),
            StayStepBars(
              labels: _onboarding ? const ['Details', 'Location', 'Photos', 'Rooms', 'Rules'] : const ['Details', 'Location', 'Photos'],
              current: _step,
            ),
            Expanded(
              child: PageTransitionSwitcher(
                duration: templateTransitionDuration,
                reverse: reverse,
                layoutBuilder: (entries) => Stack(alignment: Alignment.topCenter, children: entries),
                transitionBuilder: (child, animation, secondaryAnimation) => SharedAxisTransition(
                  fillColor: Colors.transparent,
                  animation: animation,
                  secondaryAnimation: secondaryAnimation,
                  transitionType: SharedAxisTransitionType.horizontal,
                  child: child,
                ),
                child: _editPage(),
              ),
            ),
          ]))),
          bottomNavigationBar: KeyboardDock(
            safeArea: false,
            child: ListenableBuilder(
              listenable: _rooms,
              builder: (context, _) => Obx(() {
                final saving = _ctrl.isSaving.value;
                final disabled = saving ||
                    _isFinalizing ||
                    _isUploading ||
                    _submitting ||
                    (_step == 1 && (isResolvingDistrict || selectedDistrictId == null || !hasAddressText || _landmark.isEmpty));
                return FormFooter(
                  tone: _tone,
                  primaryLabel: _primaryLabel,
                  onPrimary: disabled ? null : _handleNext,
                  primaryLoading: saving || _isFinalizing || _submitting || (_isUploading && !_askingRetry),
                  note: _onboarding && _step == _lastStep ? StaySetupStrings.dashboardOpens : null,
                  secondaryLabel: _step > 0 && !_photosOnly ? 'Back' : null,
                  onSecondary: _step > 0 && !_photosOnly && !_submitting ? _goBackPage : null,
                );
              }),
            ),
          ),
        ),
        if (_isUploading && !_askingRetry)
          StayBusy(
            message: PhotoWaitOverlay.title,
            art: SetupAssets.airplane,
            // All bytes sent: the server is still checking, so a full ring would look stuck.
            progress: overall < 1 ? overall : null,
            caption: percent >= 95 ? 'Almost done!' : '${_uploadDone.length} of $_uploadTotal photos uploaded',
          ),
        Obx(() => _ctrl.isSaving.value || _submitting ? _savingBusy() : const SizedBox.shrink()),
        if (_isFinalizing) const StayBusy(message: 'Please wait...'),
        if (_step == 1 && showAddressResolveOverlay && !_onMapPage) const StayBusy(message: 'Please wait...', art: ListingArt.compass),
      ]),
    );
  }


  String get _obLabel => switch (_page) {
        0 => StayOnboardingStrings.nextRegistration,
        1 => StayOnboardingStrings.nextLocation,
        2 => StayOnboardingStrings.confirmLocation,
        3 => StayOnboardingStrings.nextPhotos,
        4 => StayOnboardingStrings.nextRooms,
        5 => switch (_rooms.action) {
            StayRoomsAction.add => StayRoomsFormController.addLabel,
            StayRoomsAction.save => StayRoomsFormController.saveLabel,
            StayRoomsAction.next => StayOnboardingStrings.nextRules,
          },
        _ => StaySetupStrings.submit,
      };

  bool get _obDisabled =>
      _ctrl.isSaving.value ||
      _isFinalizing ||
      _isUploading ||
      _submitting ||
      (_step == 1 && (isResolvingDistrict || selectedDistrictId == null || (_sub == 1 && (!hasAddressText || _landmark.isEmpty))));

  Widget _obCta() => ListenableBuilder(
        listenable: _rooms,
        builder: (context, _) => Obx(() {
          final saving = _ctrl.isSaving.value;
          final note = _step == _lastStep ? StaySetupStrings.dashboardOpens : null;
          final disabled = _obDisabled;
          return OnbBottom(
            label: _obLabel,
            onTap: disabled ? null : _handleNext,
            enabled: !disabled,
            loading: saving || _isFinalizing || _submitting || (_isUploading && !_askingRetry),
            above: note == null
                ? null
                : Text(note, textAlign: TextAlign.center, style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, height: 1.35)),
          );
        }),
      );

  String get _backTooltip => MaterialLocalizations.of(context).backButtonTooltip;

  void _headerBack() {
    if (!_isUploading) _handleBack();
  }

  Widget _skipLabel(String text, TextEditingController ctrl) => ValueListenableBuilder<TextEditingValue>(
        valueListenable: ctrl,
        builder: (context, v, _) => OnbLabel(
          text,
          trailing: v.text.trim().isEmpty ? OnbTextAction(label: StayOnboardingStrings.skip, onTap: _busy ? null : _handleNext) : null,
        ),
      );

  Widget _obStayTypes() => Obx(() {
        final types = _types.types;
        if (types.isEmpty) {
          if (_types.isLoading.value) return PillStatusBox.loading(tone: _tone);
          return PillStatusBox.retry(tone: _tone, text: "Couldn't load stay types. Tap to retry.", onTap: _types.load);
        }
        return StayObChips(
          columns: 2,
          labels: [for (final t in types) t.name],
          selected: types.indexWhere((t) => t.id == _stayTypeId),
          onTap: (i) => setState(() {
            _stayTypeId = types[i].id;
            _dirty = true;
          }),
        );
      });

  // SO2a. Facilities only in Edit stay.
  List<Widget> _aboutBody() => [
        const OnbLabel(StayOnboardingStrings.stayName, required: true, top: false),
        StayObField(
          controller: _nameCtrl,
          focusNode: _nameFocusNode,
          maxLength: 80,
          inputFormatters: noEmojiInputFormatters,
          textCapitalization: TextCapitalization.words,
          hint: 'e.g. Himalayan Home',
        ),
        const OnbLabel(StayOnboardingStrings.stayType, required: true),
        _obStayTypes(),
        _skipLabel(StayOnboardingStrings.description, _descCtrl),
        StayObField(
          controller: _descCtrl,
          focusNode: _descFocus,
          look: OnbBoxLook.outline,
          area: true,
          maxLength: 300,
          inputFormatters: noEmojiInputFormatters,
          hint: 'Describe amenities, nearby facilities, rules...',
        ),
      ];

  Widget _obRegistrationFields() => Obx(() {
        final types = _regTypes.types;
        if (types.isEmpty) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const OnbLabel('Registration type', required: true, top: false),
            if (_regTypes.isLoading.value)
              PillStatusBox.loading(tone: _tone)
            else
              PillStatusBox.retry(tone: _tone, text: "Couldn't load registration types. Tap to retry.", onTap: _regTypes.load),
          ]);
        }
        final type = _selectedRegType;
        final isUdyam = type?.code == StayRegistrationValidators.udyamCode;
        final keep = _hasStoredNumber && _regNumCtrl.text.isEmpty;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const OnbLabel('Registration type', required: true, top: false),
          StayObPicker(
            label: 'Registration type',
            value: type?.name,
            hint: 'Select type',
            errorText: _typeFieldError,
            onTap: () => _pickRegType(types),
          ),
          if (type != null) ...[
            if (type.requiresOtherName) ...[
              const OnbLabel('Document name', required: true),
              StayObField(
                key: const ValueKey('stay-ob-document'),
                controller: _regOtherCtrl,
                focusNode: _regOtherFocus,
                inputFormatters: StayRegistrationValidators.otherNameInputFormatters,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() => _serverOtherError = null),
                hint: 'e.g. Gram Panchayat NOC',
                errorText: _otherNameFieldError,
              ),
            ],
            OnbLabel('Registration number', required: !_hasStoredNumber),
            StayObField(
              key: const ValueKey('stay-ob-number'),
              controller: _regNumCtrl,
              focusNode: _regNumFocus,
              inputFormatters: StayRegistrationValidators.registrationInputFormatters,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() => _serverNumberError = null),
              hint: isUdyam ? 'UDYAM-UK-05-0001234' : 'Registration number',
              errorText: _numberFieldError,
              helperText: keep ? StayRegistrationValidators.savedHelp : type.helpText ?? StayRegistrationValidators.registrationHelp,
              suffixText: keep ? 'Saved' : null,
            ),
          ],
        ]);
      });

  // SO2b: type dropdown, number below it, document name only for Other, GSTIN optional on the same page.
  List<Widget> _registrationBody() => [
        _obRegistrationFields(),
        _skipLabel(StayOnboardingStrings.gstin, _gstinCtrl),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _gstinCtrl,
          builder: (context, v, _) {
            final hasSaved = (_ctrl.stay.value?.hasGstin ?? false) && v.text.isEmpty;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              StayObField(
                key: const ValueKey('stay-ob-gstin'),
                controller: _gstinCtrl,
                focusNode: _gstinFocus,
                inputFormatters: StayRegistrationValidators.gstinInputFormatters,
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) => setState(() => _serverGstinError = null),
                hint: '05ABCDE1234F1Z6',
                errorText: _gstinFieldError,
                helperText: StayRegistrationValidators.gstinHelp,
                suffixText: hasSaved && !_clearGstin ? 'Saved' : null,
              ),
              if (hasSaved) _gstinRemoveLink(),
            ]);
          },
        ),
      ];

  // SO3: full-screen map, city search on top, bottom confirm card; the pin is placed by a tap as before.
  Widget _pinPage() {
    final safeTop = MediaQuery.paddingOf(context).top;
    final hasGps = userLocation != null;
    final hint = hasGps
        ? (selectedLocation != null ? 'Pinned — tap inside your district to adjust' : 'Tap inside your district to pin your stay')
        : 'Waiting for your GPS location...';
    return Stack(
      key: const ValueKey('ob-2'),
      children: [
        Positioned.fill(
          child: hasGps
              ? ColoredBox(color: StayOwnerInk.mapBase, child: pinMap())
              : LayoutBuilder(builder: (context, box) => MapWait3D(tone: _tone, text: 'Getting your location...', height: box.maxHeight / DS.s(1))),
        ),
        Positioned(
          left: 0,
          top: 0,
          right: 0,
          height: safeTop + DS.s(150),
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [OnbLook.deep.withValues(alpha: Alpha.high), OnbLook.deep.withValues(alpha: Alpha.none)],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: OnbLook.headerSide,
          top: safeTop + OnbLook.headerGap,
          right: OnbLook.headerSide,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: DS.sym(h: 8, v: 6), child: OnbProgressBar(count: _pageCount, index: _page)),
            Row(children: [
              OnbHeaderButton(tapKey: OnbHeader.backKey, icon: Icons.chevron_left_rounded, label: _backTooltip, onTap: _headerBack),
              Gap.h(10),
              Expanded(child: mapOverlay ?? const SizedBox.shrink()),
            ]),
          ]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: DS.insets(l: 12, r: 16, b: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: Text(StayOnboardingStrings.osm, style: Ink3D.text(9.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0))),
                if (hasGps)
                  Tooltip(
                    message: StayOnboardingStrings.myLocation,
                    excludeFromSemantics: true,
                    child: Tap3D(
                      onTap: recenterOnUser,
                      label: StayOnboardingStrings.myLocation,
                      child: Container(
                        width: HeaderButton3D.size,
                        height: HeaderButton3D.size,
                        padding: DS.all(7),
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: Ink3D.whiteBtn),
                        child: Image.asset(ListingArt.compass, fit: BoxFit.contain),
                      ),
                    ),
                  ),
              ]),
            ),
            _pinCard(hint),
          ]),
        ),
        // Signup only.
        if (_onboarding) Positioned.fill(child: PinHowToHost(line: CreateStrings.howtoStay, tone: ListingTone.indigo)),
      ],
    );
  }

  Widget _pinCard(String hint) {
    final district = resolvedDistrictName;
    final place = trimmedAddress;
    final resolving = isResolvingDistrict;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: DS.br(const BorderRadius.vertical(top: Radius.circular(OnbLook.sheetRadius))),
        boxShadow: OnbLook.sheetShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: DS.gapInsets(l: OnbLook.side, t: 20, r: OnbLook.side),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Semantics(header: true, child: Text(StayOnboardingStrings.pinHeading, style: OnbLook.titleStyle(21))),
            Gap.v(6),
            HintLine3D(tone: _tone, busy: isFetchingBoundary, text: hint),
            if (resolving || district != null)
              Container(
                padding: DS.sym(h: 16, v: 13),
                decoration: BoxDecoration(color: OnbLook.tint, borderRadius: DS.circular(20)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    resolving ? StayOnboardingStrings.detecting : (place.isEmpty ? StayOnboardingStrings.noValue : place),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: OnbLook.valueStyle,
                  ),
                  if (!resolving && district != null)
                    Text(StayOnboardingStrings.districtLine(district), style: Ink3D.text(12.5, FontWeight.w400, OnbLook.copy, letterSpacing: 0)),
                ]),
              ),
          ]),
        ),
        _obCta(),
      ]),
    );
  }

  String _placeText(String? value) => value ?? (isResolvingDistrict ? StayOnboardingStrings.detecting : StayOnboardingStrings.noValue);

  // SO3d: district and city read-only from the pin, address required (500 with counter).
  List<Widget> _addressBody() => [
        const OnbLabel(StayOnboardingStrings.district, required: true, top: false),
        StayObReadOnly(_placeText(resolvedDistrictName)),
        const OnbLabel(StayOnboardingStrings.city),
        StayObReadOnly(_placeText(resolvedCityName)),
        const OnbLabel(StayOnboardingStrings.landmark, required: true),
        StayObField(
          key: const ValueKey('stay-ob-landmark'),
          controller: _landmarkCtrl,
          focusNode: _landmarkFocus,
          look: OnbBoxLook.outline,
          inputFormatters: [...noEmojiInputFormatters, LengthLimitingTextInputFormatter(120)],
          hint: StayOnboardingStrings.landmarkHint,
        ),
        const OnbLabel(StayOnboardingStrings.address, required: true),
        StayObField(
          key: const ValueKey('stay-ob-address'),
          controller: addressController,
          focusNode: addressFocusNode,
          look: OnbBoxLook.outline,
          area: true,
          maxLength: addressMaxLength,
          inputFormatters: noEmojiInputFormatters,
          hint: 'Street, landmark, nearby place...',
        ),
      ];

  Widget _obPhotos() {
    _ctrl.stay.value;
    final max = _maxPhotos;
    final slots = _photos.length > max ? _photos.length : max;
    Widget slot(int i) => i < _photos.length
        ? _photoTile(i, across: i == 0 || slots == 2 ? 1 : 3)
        : StayObPhotoSlot(
            key: ValueKey('stay-ob-slot-$i'),
            label: i == 0 ? '${StayOnboardingStrings.addStayPhotos}, ${StayOnboardingStrings.cameraOrGallery}' : StaySetupStrings.addPhoto,
            cover: i == 0 ? StaySetupStrings.cover : null,
            onTap: _pickPhoto,
          );
    final rest = slots - 1;
    final perRow = rest < 3 ? rest : 3;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const OnbLabel(StayOnboardingStrings.photos, required: true, top: false),
      SizedBox(height: DS.s(196), child: slot(0)),
      for (var from = 1; from < slots; from += perRow) ...[
        Gap.v(10),
        SizedBox(
          height: DS.s(96),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = from; i < from + perRow; i++) ...[
              if (i > from) Gap.h(10),
              Expanded(child: i < slots ? slot(i) : const SizedBox.shrink()),
            ],
          ]),
        ),
      ],
      Padding(
        padding: DS.insets(t: 8, r: 4),
        child: Text(StaySetupStrings.photoMeter(_photos.length, max), textAlign: TextAlign.end, style: Ink3D.text(12.5, FontWeight.w700, OnbLook.navy, letterSpacing: 0)),
      ),
      Text(StayOnboardingStrings.cameraOrGallery, textAlign: TextAlign.center, style: OnbLook.captionStyle),
      if (_photoError != null) _photoErrorLine(),
    ]);
  }

  Widget _obStepPage() {
    final page = _page;
    final (String title, String sub) = switch (page) {
      0 => (StayOnboardingStrings.aboutHeading, StayOnboardingStrings.aboutSub),
      1 => (StayOnboardingStrings.registrationHeading, StayOnboardingStrings.registrationSub),
      3 => (StayOnboardingStrings.addressHeading, StayOnboardingStrings.addressSub),
      4 => (StayOnboardingStrings.photosHeading, StayGateStrings.photoHint),
      5 => (StayOnboardingStrings.roomsHeading, StayRoomsFormController.onboardingHint),
      _ => (StayOnboardingStrings.rulesHeading, StayOnboardingStrings.rulesSub),
    };
    final Widget body = switch (page) {
      0 => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _aboutBody()),
      1 => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _registrationBody()),
      3 => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _addressBody()),
      4 => Obx(_obPhotos),
      5 => StayRoomsForm(controller: _rooms, tone: _tone, plain: true),
      _ => StayRulesForm(controller: _rules, tone: _tone, plain: true),
    };
    final rejected = page == 0 && (_ctrl.stay.value?.isRejected ?? false);
    return OnbShell(
      key: ValueKey('ob-$page'),
      title: title,
      sub: sub,
      segments: _pageCount,
      segment: page,
      onBack: _gatedFirstPage ? null : _headerBack,
      onMenu: _gatedFirstPage ? (_) => _openMenu() : null,
      backLabel: _backTooltip,
      menuLabel: StaySetupStrings.menuLabel,
      lead: rejected
          ? StayStrip(
              art: ListingArt.warning,
              text: StaySetupStrings.notApproved(_ctrl.stay.value?.rejectedReason),
              fill: StayLook.redSoft,
              ink: StayLook.redText,
              margin: EdgeInsets.zero,
            )
          : null,
      body: body,
      footer: _obCta(),
    );
  }

  Widget _onboardingScaffold() {
    if (!_onMapPage) return _obStepPage();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: DesignColors.scaffold,
        body: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: KeyboardShield(child: _pinPage())),
      ),
    );
  }

  Widget _stayTypeGrid() => Obx(() {
        final types = _types.types;
        if (types.isEmpty) {
          if (_types.isLoading.value) return PillStatusBox.loading(tone: _tone);
          return PillStatusBox.retry(tone: _tone, text: "Couldn't load stay types. Tap to retry.", onTap: _types.load);
        }
        return OptionTileGrid(
          tone: _tone,
          columns: 2,
          items: StayOptionTiles.stayTypes([for (final t in types) t.name]),
          isSelected: (i) => _stayTypeId == types[i].id,
          onTap: (i) => setState(() {
            _stayTypeId = types[i].id;
            _dirty = true;
          }),
        );
      });

  Widget _nameField() => PillField(
        tone: _tone,
        controller: _nameCtrl,
        focusNode: _nameFocusNode,
        maxLength: 80,
        inputFormatters: noEmojiInputFormatters,
        textCapitalization: TextCapitalization.words,
        hint: 'e.g. Himalayan Home',
      );

  Widget _descField() => PillField(
        tone: _tone,
        controller: _descCtrl,
        maxLines: 3,
        maxLength: 300,
        inputFormatters: noEmojiInputFormatters,
        hint: 'Describe amenities, nearby facilities, rules...',
      );

  Widget _card({required String art, required String title, required Widget child, bool optional = false}) =>
      StaySectionCard(art: art, title: title, requiredMark: !optional, optional: optional, child: child);

  // Edit stay step 2, drawn from the mixin's public state.
  Widget _editPinCard() {
    final pinned = selectedLocation;
    final overlay = mapOverlay;
    final map = pinMap();
    return KeyedSubtree(
      key: const ValueKey(1),
      child: _card(
        art: ListingArt.roundPushpin,
        title: 'Pin Your Location',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          HintLine3D(
            tone: _tone,
            busy: isFetchingBoundary,
            text: userLocation != null
                ? (pinned != null ? 'Pinned — tap inside your district to adjust' : 'Tap inside your district to pin your stay')
                : 'Waiting for your GPS location...',
          ),
          if (userLocation == null)
            MapWait3D(tone: _tone, text: 'Getting your location...')
          else
            MapFrame3D(
              onMyLocation: recenterOnUser,
              child: overlay == null ? map : Stack(children: [Positioned.fill(child: map), Positioned(left: DS.s(10), top: DS.s(10), right: DS.s(10), child: overlay)]),
            ),
          Visibility(
            visible: pinned != null,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: CoordsLine3D(
              tone: _tone,
              text: pinned == null ? '' : '${pinned.latitude.toStringAsFixed(5)}, ${pinned.longitude.toStringAsFixed(5)}',
              credit: '© OpenStreetMap contributors',
            ),
          ),
        ]),
      ),
    );
  }

  List<Widget> _editAddressCards() {
    Widget place(String label, String art, String? value, {bool isRequired = false}) => PillPickerField(
          tone: _tone,
          label: label,
          requiredMark: isRequired,
          firstLabel: isRequired,
          leadingArt: art,
          value: value ?? (isResolvingDistrict ? 'Detecting…' : '—'),
          trailing: value != null ? GpsDot3D(tone: _tone) : const SizedBox.shrink(),
          onTap: null,
        );
    return [
      StaySectionCard(
        art: ListingArt.worldMap,
        title: 'District & City',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          place('District', ListingArt.roundPushpin, resolvedDistrictName, isRequired: true),
          place('City / Area (optional)', ListingArt.worldMap, resolvedCityName),
        ]),
      ),
      _card(
        art: ListingArt.roundPushpin,
        title: StayOnboardingStrings.landmark,
        child: PillField(
          key: const ValueKey('stay-edit-landmark'),
          tone: _tone,
          controller: _landmarkCtrl,
          focusNode: _landmarkFocus,
          maxLength: 120,
          inputFormatters: noEmojiInputFormatters,
          hint: StayOnboardingStrings.landmarkHint,
          leadingArt: ListingArt.roundPushpin,
        ),
      ),
      _card(
        art: ListingArt.stay,
        title: 'Address',
        child: PillField(
          tone: _tone,
          controller: addressController,
          focusNode: addressFocusNode,
          maxLength: addressMaxLength,
          inputFormatters: noEmojiInputFormatters,
          hint: 'Street, landmark, nearby place...',
          leadingArt: ListingArt.stay,
          suffix: isResolvingDistrict ? SizedBox(width: DS.s(16), height: DS.s(16), child: CircularProgressIndicator(strokeWidth: DS.s(2), color: _tone.g2)) : null,
        ),
      ),
    ];
  }

  Widget _detailsStep() => SingleChildScrollView(
        key: const ValueKey(0),
        padding: EdgeInsets.only(bottom: DS.s(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_onboarding && (_ctrl.stay.value?.isRejected ?? false))
            StayStrip(
              art: ListingArt.warning,
              text: StaySetupStrings.notApproved(_ctrl.stay.value?.rejectedReason),
              fill: StayLook.redSoft,
              ink: StayLook.redText,
              margin: DS.insets(l: 18, t: 14, r: 18),
            ),
          _card(
            art: ListingArt.stay,
            title: 'Stay Name',
            child: _nameField(),
          ),
          _card(
            art: ListingArt.stay,
            title: 'Stay Type',
            child: _stayTypeGrid(),
          ),
          _registrationCard(),
          _gstinCard(),
          _card(
            art: ListingArt.sunrise,
            title: 'Facilities',
            optional: true,
            child: Wrap(
              spacing: DS.gh(8),
              runSpacing: DS.gv(8),
              children: [
                for (final o in StayOptionSets.facilities)
                  ChoicePill(
                    tone: _tone,
                    label: o.label,
                    check: true,
                    selected: _facilities.contains(o.value),
                    onTap: () => setState(() {
                      if (!_facilities.remove(o.value)) _facilities.add(o.value);
                      _dirty = true;
                    }),
                  ),
              ],
            ),
          ),
          _card(
            art: ListingArt.speechBalloon,
            title: 'Description',
            optional: true,
            child: _descField(),
          ),
        ]),
      );

  void _selectRegType(String? v) => setState(() {
        _regTypeId = v;
        _serverTypeError = null;
        _serverOtherError = null;
        _serverNumberError = null;
        _dirty = true;
      });

  Future<void> _pickRegType(List<StayRegistrationTypeModel> types) async {
    FocusScope.of(context).unfocus();
    final picked = await Sheet3D.show<String>(
      context,
      builder: (sheetCtx) => Sheet3D(
        tone: _tone,
        grip: true,
        showClose: false,
        padding: DS.insets(l: 18, r: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: DS.gapInsets(b: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text('Registration type', style: Ink3D.text(21, FontWeight.w700, Ink3D.title, height: 1.2)),
                    ),
                  ),
                  Gap.h(10),
                  ExcludeSemantics(child: Art3D(asset: ListingArt.clipboard, size: 52, shadowBlur: 4, shadowOffset: const Offset(3, 5))),
                ],
              ),
            ),
            for (var i = 0; i < types.length; i++)
              BigOptionRow(
                title: types[i].name,
                compact: true,
                radio: false,
                outlined: true,
                selected: types[i].id == _regTypeId,
                onTap: () => Navigator.pop(sheetCtx, types[i].id),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _selectRegType(picked);
  }

  Widget _registrationCard() => _card(art: ListingArt.clipboard, title: 'Registration', child: _registrationFields());

  Widget _registrationFields() => Obx(() {
          final types = _regTypes.types;
          if (types.isEmpty) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const FieldLabel('Registration type', first: true),
              if (_regTypes.isLoading.value)
                PillStatusBox.loading(tone: _tone)
              else
                PillStatusBox.retry(tone: _tone, text: "Couldn't load registration types. Tap to retry.", onTap: _regTypes.load),
            ]);
          }
          final type = _selectedRegType;
          final isUdyam = type?.code == StayRegistrationValidators.udyamCode;
          final numberHint = isUdyam ? 'UDYAM-UK-05-0001234' : 'Registration number';
          final keep = _hasStoredNumber && _regNumCtrl.text.isEmpty;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PillPickerField(
              key: ValueKey(type?.id),
              tone: _tone,
              requiredMark: true,
              label: 'Registration type',
              value: type?.name,
              hint: 'Select type',
              errorText: _typeFieldError,
              onTap: () => _pickRegType(types),
            ),
            if (type != null) ...[
              if (type.requiresOtherName)
                PillField(
                  tone: _tone,
                  label: 'Document name',
                  requiredMark: true,
                  firstLabel: false,
                  controller: _regOtherCtrl,
                  focusNode: _regOtherFocus,
                  inputFormatters: StayRegistrationValidators.otherNameInputFormatters,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() => _serverOtherError = null),
                  hint: 'e.g. Gram Panchayat NOC',
                  errorText: _otherNameFieldError,
                ),
              PillField(
                tone: _tone,
                label: 'Registration number',
                requiredMark: !_hasStoredNumber,
                firstLabel: false,
                controller: _regNumCtrl,
                focusNode: _regNumFocus,
                inputFormatters: StayRegistrationValidators.registrationInputFormatters,
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) => setState(() => _serverNumberError = null),
                hint: numberHint,
                errorText: _numberFieldError,
                helperText: keep ? StayRegistrationValidators.savedHelp : type.helpText ?? StayRegistrationValidators.registrationHelp,
                suffixText: keep ? 'Saved' : null,
              ),
            ],
          ]);
        });

  Widget _gstinCard() => _card(art: ListingArt.moneyBag, title: 'GSTIN', optional: true, child: _gstinFields());

  Widget _gstinFields() {
    final hasSaved = (_ctrl.stay.value?.hasGstin ?? false) && _gstinCtrl.text.isEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PillField(
          tone: _tone,
          controller: _gstinCtrl,
          focusNode: _gstinFocus,
          inputFormatters: StayRegistrationValidators.gstinInputFormatters,
          textCapitalization: TextCapitalization.characters,
          onChanged: (_) => setState(() => _serverGstinError = null),
          hint: '05ABCDE1234F1Z6',
          errorText: _gstinFieldError,
          helperText: StayRegistrationValidators.gstinHelp,
          suffixText: hasSaved && !_clearGstin ? 'Saved' : null,
        ),
        if (hasSaved) _gstinRemoveLink(),
      ]);
  }

  Widget _gstinRemoveLink() => LinkLine3D(
        text: _clearGstin ? 'Will be removed · Undo' : 'Saved · Remove',
        color: _clearGstin ? Form3D.errorText : _tone.text,
        onTap: () => setState(() {
          _clearGstin = !_clearGstin;
          _serverGstinError = null;
          _dirty = true;
        }),
      );

  Widget _photoTile(int i, {int across = 3}) {
    final p = _photos[i];
    final decode = (MediaQuery.sizeOf(context).width / across * MediaQuery.devicePixelRatioOf(context)).round().clamp(1, KitPhoto.maxDecodePx);
    final image = p.local != null
        ? Image.file(p.local!, fit: BoxFit.cover, width: double.infinity, height: double.infinity, cacheWidth: decode)
        : CachedNetworkImage(
            imageUrl: p.remote!.url,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            memCacheWidth: decode,
            placeholder: (_, _) => const TemplatePlaceholder(radius: 0, height: double.infinity),
            errorWidget: (_, _, _) => const TemplatePlaceholder(radius: 0, height: double.infinity),
          );
    return PhotoTile3D(
      key: ObjectKey(p),
      image: image,
      coverLabel: i == 0 ? StaySetupStrings.cover : null,
      onRemove: () => _removePhoto(i),
      onChange: p.remote != null ? () => _changePhoto(i) : null,
      error: _isRefused(p) ? PhotoCheck.rejected : null,
      onErrorTap: () => _changePhoto(i),
      changeLabel: StaySetupStrings.changePhoto,
      wideChange: true,
    );
  }

  Widget _hiddenPhotoTile(StayPhotoModel p, String reason) {
    final decode = (MediaQuery.sizeOf(context).width / 3 * MediaQuery.devicePixelRatioOf(context)).round().clamp(1, KitPhoto.maxDecodePx);
    return Semantics(
      key: ValueKey('hidden-photo-${p.id}'),
      label: reason,
      child: Opacity(
        opacity: Alpha.v72,
        child: ClipRRect(
          borderRadius: DS.circular(14),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CachedNetworkImage(
                imageUrl: p.url,
                fit: BoxFit.cover,
                memCacheWidth: decode,
                placeholder: (_, _) => const TemplatePlaceholder(radius: 0, height: double.infinity),
                errorWidget: (_, _, _) => const TemplatePlaceholder(radius: 0, height: double.infinity),
              ),
              Center(child: ExcludeSemantics(child: Art3D(asset: ListingArt.locked, size: 26))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoErrorLine() => Padding(
        padding: EdgeInsets.only(top: DS.gv(6)),
        child: Semantics(liveRegion: true, child: Text(_photoError!, style: Ink3D.text(12, FontWeight.w600, DesignColors.error))),
      );

  Widget _photosStep() {
    _ctrl.stay.value;
    _planTick();
    final hidden = _ctrl.stay.value?.hiddenPhotos ?? const <StayPhotoModel>[];
    final hiddenReason = hidden.isEmpty ? '' : StayGateStrings.photoInactive(PlanGate.limit(PlanKey.photos));
    final max = _maxPhotos;
    final left = max - _photos.length;
    final upsell = left <= 0 && PlanGate.loaded && PlanGate.canUpgrade;
    final add = PhotoAddTile3D(
      tone: _tone,
      label: StaySetupStrings.addPhoto,
      onTap: () => PlanGate.addTap(context, full: left <= 0, gate: StayGateStrings.photoGate, onAdd: _pickPhoto),
    );
    final tiles = <Widget>[
      for (var i = 0; i < _photos.length; i++) _photoTile(i),
      for (final p in hidden) _hiddenPhotoTile(p, hiddenReason),
      if (upsell)
        KeyedSubtree(key: GateKeys.softRow, child: add)
      else if (left > 0)
        add
      else
        Opacity(opacity: Alpha.v40, child: PhotoAddTile3D(tone: _tone, label: StaySetupStrings.addPhoto, onTap: null)),
    ];
    final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(alignment: Alignment.centerRight, child: Text(StaySetupStrings.photoMeter(_photos.length, max), style: Ink3D.text(13, FontWeight.w700, _tone.text))),
            Gap.v(10),
            if (_photos.isEmpty && hidden.isEmpty)
              PhotoDropZone3D(tone: _tone, title: 'Add Stay Photos', subtitle: 'Camera or Gallery', onTap: _pickPhoto)
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                clipBehavior: Clip.none,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: DS.gh(10), mainAxisSpacing: DS.gv(10)),
                itemCount: tiles.length,
                itemBuilder: (_, i) => tiles[i],
              ),
            if (_photos.isNotEmpty && left <= 0 && !upsell)
              Padding(
                padding: EdgeInsets.only(top: DS.gv(8)),
                child: Text('${_photos.length} of $max · limit reached', textAlign: TextAlign.center, style: Ink3D.text(11.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
              ),
            if (hidden.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: DS.gv(8)),
                child: Text(hiddenReason, style: Ink3D.text(11.5, FontWeight.w500, Ink3D.grey, height: 1.35, letterSpacing: 0)),
              ),
            if (_photoError != null) _photoErrorLine(),
            Gap.v(8),
            Text(StayGateStrings.photoHint, style: Ink3D.text(12, FontWeight.w400, Ink3D.grey)),
          ]);
    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: DS.s(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _card(art: ListingArt.camera, title: StaySetupStrings.photosTitle, child: content),
      ]),
    );
  }
}
