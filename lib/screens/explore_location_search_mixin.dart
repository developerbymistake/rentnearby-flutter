import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../config/module_palette.dart';
import '../design/design.dart';
import '../controllers/location_controller.dart';
import '../features/nearby/controllers/nearby_centre_controller.dart';
import '../models/location_context.dart';
import '../models/place_result_model.dart';
import '../utils/app_toast.dart';
import '../widgets/location_search_sheet.dart';

/// Shared location-search behavior, shared by Stay and Taxi screens.
///
/// Thin per-screen forwarder — all session state (the precise pin, its
/// label, the resolving flag, the pre-search snapshot, the generation
/// counter) lives on [LocationController] itself, fully shared between
/// screens, exactly like manual city-switch already is. This is
/// what makes searching a precise spot on one screen move the *other*
/// screen's camera/radius to that exact same spot too, not just the same
/// district. See `LocationController`'s "Location-search session API"
/// section for the actual logic.
mixin ExploreLocationSearchMixin<T extends StatefulWidget> on State<T> {
  LocationController get _locSearchCtrl => Get.find<LocationController>();

  LatLng get searchCenter => _locSearchCtrl.effectiveSearchCenter;
  bool get isSearchActive => _locSearchCtrl.searchPinOverride.value != null;
  String? get searchOverrideLabel => _locSearchCtrl.searchPinLabel.value;
  bool get searchResolving => _locSearchCtrl.searchResolving.value;
  ModulePalette get searchPalette => templateModulePalette;

  /// Tap handler for the search toggle button.
  Future<void> onSearchToggleTap(BuildContext context) async {
    if (searchResolving) return; // guards double-tap during the async resolve
    if (isSearchActive) {
      _locSearchCtrl.endSearchOverride();
      return;
    }
    final picked = await LocationSearchSheet.show(context, bias: searchCenter, palette: searchPalette,
        preferState: _locSearchCtrl.effectiveDistrict?.stateName);
    if (picked == null || !mounted) return;
    await _applyPickedPlace(picked);
  }

  // Map screens are now pushed/popped on demand, so this State can be disposed
  // mid-resolve — release the shared resolving flag or the search toggle stays disabled.
  bool _abandonResolve(int generation) {
    if (!_locSearchCtrl.isCurrentSearchGeneration(generation)) return true;
    if (mounted) return false;
    _locSearchCtrl.searchResolving.value = false;
    return true;
  }

  // Photon found the place: it is used as a plain pin even outside every district, never refused with a toast.
  void _pinOnly(PlaceResult picked) {
    _locSearchCtrl.searchResolving.value = false;
    NearbyCentreController.to.setPin(picked.latLng, picked.name);
  }

  Future<void> _applyPickedPlace(PlaceResult picked) async {
    final myGeneration = _locSearchCtrl.beginSearchResolve();
    try {
      final ctx = await _locSearchCtrl.resolveDistrictAt(
          picked.latLng.latitude, picked.latLng.longitude);
      if (_abandonResolve(myGeneration)) return;
      final nearestCity = ctx.nearestCity;
      if (nearestCity == null) {
        _pinOnly(picked);
        return;
      }
      _locSearchCtrl.beginSearchOverride(
          ctx.district, nearestCity, picked.latLng, picked.name);
    } on DistrictNotFoundException {
      if (_abandonResolve(myGeneration)) return;
      _pinOnly(picked);
    } catch (_) {
      if (_abandonResolve(myGeneration)) return;
      _locSearchCtrl.searchResolving.value = false;
      AppToast.error('Could not search that location. Please try again.');
    }
  }
}
