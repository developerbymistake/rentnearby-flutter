import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../config/app_routes.dart';
import '../../design/design.dart';
import '../../utils/app_toast.dart';
import '../outings/dates/outing_travel.dart';
import '../outings/dates/travel_details_screen.dart';
import '../outings/outing_route_names.dart';
import 'controllers/trip_taxi_request_controller.dart';
import 'enquiries/my_enquiries_screen.dart';
import 'screens/trip_taxi_request_screen.dart';
import 'screens/trip_taxi_request_status_screen.dart';
import 'screens/trip_replies_screen.dart';
import 'screens/trip_stay_screen.dart';
import 'trip_navigation.dart';
import 'trip_strings.dart';
import 'utils/taxi_result.dart';
import 'utils/trip_clock.dart';
import 'widgets/trip_not_found_view.dart';

Map<dynamic, dynamic> _args() {
  final a = Get.arguments;
  return a is Map ? a : const {};
}

String? _text(Object? v) => v is String && v.isNotEmpty ? v : null;

final List<GetPage> tripPages = [
  GetPage(
    name: AppRoutes.tripTaxiRequest,
    page: () {
      final a = _args();
      return TripTaxiRequestRoute(tripId: _text(a['tripId']), keepChoices: a['keepChoices'] != false);
    },
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.tripTaxiStatus,
    page: () {
      final a = _args();
      return TripTaxiStatusRoute(tripId: _text(a['tripId']), requestId: _text(a['requestId']));
    },
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.tripStay,
    page: () => const TripStayScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.tripReplies,
    page: () => const TripRepliesScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: AppRoutes.myEnquiries,
    page: () => const MyEnquiriesScreen(),
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
  GetPage(
    name: OutingRouteNames.travelDetails,
    page: () {
      final a = _args();
      return TravelDetailsRoute(tripId: _text(a[OutingRouteArgs.tripId]), purpose: TravelDetailsRoute.purposeOf(a[OutingRouteArgs.purpose]));
    },
    customTransition: TemplateTransition(),
    transitionDuration: templateTransitionDuration,
  ),
];

Widget _loadingPage() => Scaffold(
      backgroundColor: DesignColors.surface,
      body: Center(child: KitDots(color: ListingTone.indigo.g2)),
    );

class TripTaxiRequestRoute extends StatefulWidget {
  const TripTaxiRequestRoute({super.key, required this.tripId, this.keepChoices = true});

  final String? tripId;
  final bool keepChoices;

  @override
  State<TripTaxiRequestRoute> createState() => _TripTaxiRequestRouteState();
}

// The plan's place names (case B) come from the outing; the request itself reads only pickup places.
class _TripTaxiRequestRouteState extends State<TripTaxiRequestRoute> {
  final TripTaxiRequestController _req = TripTaxiRequestController.to;
  OutingTravel? _travel;

  @override
  void initState() {
    super.initState();
    if (!widget.keepChoices) _req.form.value = null;
    final id = widget.tripId;
    if (id != null) {
      OutingTravel.load(id).then((r) {
        if (mounted) setState(() => _travel = r.valueOrNull);
      });
    }
  }

  Map<DateTime, List<String>> _byDate(OutingTravel t) {
    final start = t.start;
    if (start == null || !t.places.hasDays) return const {};
    final out = <DateTime, List<String>>{};
    for (final p in t.placeItems) {
      final d = p.day;
      if (d == null) continue;
      out.putIfAbsent(TripClock.dateOnly(start).add(Duration(days: d - 1)), () => []).add(p.name);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.tripId;
    if (id == null) {
      return Scaffold(backgroundColor: DesignColors.surface, body: SafeArea(child: ListView(children: const [TripNotFoundView()])));
    }
    final t = _travel;
    return TripTaxiRequestScreen(
      controller: _req,
      tripId: id,
      placeNames: t?.placeItems.map((p) => p.name).toList() ?? const [],
      placesByDate: t == null ? const {} : _byDate(t),
      onSent: (r) => TripNavigation.openTaxiStatus(tripId: r.tripId, requestId: r.id, replace: true),
    );
  }
}

class TripTaxiStatusRoute extends StatefulWidget {
  const TripTaxiStatusRoute({super.key, required this.tripId, required this.requestId});

  final String? tripId;
  final String? requestId;

  @override
  State<TripTaxiStatusRoute> createState() => _TripTaxiStatusRouteState();
}

class _TripTaxiStatusRouteState extends State<TripTaxiStatusRoute> {
  String? _requestId;

  @override
  void initState() {
    super.initState();
    _requestId = widget.requestId;
    if (_requestId == null) WidgetsBinding.instance.addPostFrameCallback((_) => _resolve());
  }

  Future<void> _resolve() async {
    final tripId = widget.tripId;
    if (tripId != null) {
      var res = await TripTaxiRequestController.to.loadForTrip(tripId);
      if (res case TaxiRefused(rateLimited: true, :final retryAfterSeconds) when mounted) {
        await Future<void>.delayed(Duration(seconds: retryAfterSeconds ?? 1));
        if (!mounted) return;
        res = await TripTaxiRequestController.to.loadForTrip(tripId);
      }
      if (!mounted) return;
      final r = res.valueOrNull;
      if (r != null && r.tripId == tripId) {
        setState(() => _requestId = r.id);
        return;
      }
      if (res is! TaxiOk && res is! TaxiNotFound) {
        AppToast.warning(TripStrings.couldNotLoad);
        TripNavigation.backToPlan();
        return;
      }
    }
    _openRequest(false);
  }

  void _openRequest(bool keepChoices) {
    final tripId = widget.tripId;
    if (tripId != null) {
      TripNavigation.openTaxiRequest(tripId, keepChoices: keepChoices, replace: true);
    } else {
      Get.back();
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = _requestId;
    if (id == null) return _loadingPage();
    return TripTaxiRequestStatusScreen(
      requestId: id,
      onDone: TripNavigation.backToPlan,
      onOpenRequest: ({required bool keepChoices}) => _openRequest(keepChoices),
    );
  }
}
