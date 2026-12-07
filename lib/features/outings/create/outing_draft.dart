import 'package:uuid/uuid.dart';

import '../../buddy/shared/buddy_json.dart';
import '../models/outing_models.dart';
import '../outing_rules.dart';
import '../outing_strings.dart';
import '../../rides/create/ride_meet_rules.dart';
import 'create_strings.dart';

enum OutingDateMode { exact, rough }

/// Immutable create draft (plan, event or ride). Live text never sits here while typing: the shell commits the name and About
/// controllers on step change, blur or 500 ms idle. One [clientTripId] per draft, kept across retries and restarts.
class OutingDraft {
  const OutingDraft({
    required this.clientTripId,
    required this.kind,
    this.step = 0,
    this.city,
    this.spot,
    this.title = '',
    this.titleEdited = false,
    this.dateMode = OutingDateMode.rough,
    this.start,
    this.end,
    this.months = OutingRules.windowMonthsDefault,
    this.eventDate,
    this.eventMinutes,
    required this.seats,
    this.joinGender = JoinGender.anyone,
    this.visibility = OutingVisibility.public,
    this.about = '',
    this.aboutEdited = false,
    this.usedChips = const [],
    this.meetPlace,
    this.meetArea,
    this.meetState,
    this.meetPoint,
    this.meetLandmark = '',
  });

  factory OutingDraft.fresh(OutingKind kind, {String? clientTripId}) =>
      OutingDraft(clientTripId: clientTripId ?? const Uuid().v4(), kind: kind, seats: defaultSeats(kind));

  static int defaultSeats(OutingKind kind) => kind.isTimed ? OutingRules.seatsMax : 6;

  final String clientTripId;
  final OutingKind kind;
  final int step;

  /// Plan: the picked city. Event: the picked city of the device district (the venue).
  final OutingCity? city;
  final OutingSpot? spot;
  final String title;
  final bool titleEdited;
  final OutingDateMode dateMode;
  final DateTime? start;
  final DateTime? end;
  final int months;
  final DateTime? eventDate;
  final int? eventMinutes;
  final int seats;
  final JoinGender joinGender;
  final OutingVisibility? visibility;
  final String about;
  final bool aboutEdited;
  final List<String> usedChips;

  /// Ride meeting point: the Photon place, its district and state, the pin and the typed landmark.
  final String? meetPlace;
  final String? meetArea;
  final String? meetState;
  final GeoPoint? meetPoint;

  final String meetLandmark;

  bool get isEvent => kind == OutingKind.event;
  bool get isRide => kind == OutingKind.ride;

  bool get hasMeetPlace => meetPlace != null && meetPoint != null;

  String get meetName => meetPlace == null ? '' : RideMeetRules.nameOf(meetPlace!, meetArea);

  String? get meetDetail {
    final a = meetArea;
    if (a != null && a.trim().isNotEmpty) return CreateStrings.districtLine(a.trim());
    final s = meetState?.trim();
    return s == null || s.isEmpty ? null : s;
  }

  String get autoTitle => !isEvent && city != null ? '${city!.name} trip' : '';

  OutingDraft copyWith({
    int? step,
    OutingCity? city,
    bool clearCity = false,
    OutingSpot? spot,
    bool clearSpot = false,
    String? title,
    bool? titleEdited,
    OutingDateMode? dateMode,
    DateTime? start,
    DateTime? end,
    bool clearRange = false,
    int? months,
    DateTime? eventDate,
    int? eventMinutes,
    bool clearEventTime = false,
    int? seats,
    JoinGender? joinGender,
    OutingVisibility? visibility,
    String? about,
    bool? aboutEdited,
    List<String>? usedChips,
    String? meetPlace,
    String? meetArea,
    String? meetState,
    GeoPoint? meetPoint,
    bool clearMeet = false,
    bool clearPlace = false,
    String? meetLandmark,
  }) =>
      OutingDraft(
        clientTripId: clientTripId,
        kind: kind,
        step: step ?? this.step,
        city: clearCity ? null : (city ?? this.city),
        spot: clearCity || clearSpot ? null : (spot ?? this.spot),
        title: title ?? this.title,
        titleEdited: titleEdited ?? this.titleEdited,
        dateMode: dateMode ?? this.dateMode,
        start: clearRange ? null : (start ?? this.start),
        end: clearRange ? null : (end ?? this.end),
        months: months ?? this.months,
        eventDate: clearEventTime ? null : (eventDate ?? this.eventDate),
        eventMinutes: clearEventTime ? null : (eventMinutes ?? this.eventMinutes),
        seats: seats ?? this.seats,
        joinGender: joinGender ?? this.joinGender,
        visibility: visibility ?? this.visibility,
        about: about ?? this.about,
        aboutEdited: aboutEdited ?? this.aboutEdited,
        usedChips: usedChips ?? this.usedChips,
        meetPlace: clearMeet || clearPlace ? null : (meetPlace ?? this.meetPlace),
        meetArea: clearMeet || clearPlace ? null : (meetArea ?? (meetPlace != null ? null : this.meetArea)),
        meetState: clearMeet || clearPlace ? null : (meetPlace != null ? meetState : this.meetState),
        meetPoint: clearMeet ? null : (meetPoint ?? this.meetPoint),
        meetLandmark: meetLandmark ?? this.meetLandmark,
      );

  bool rangeValid(DateTime now) => start != null && end != null && OutingRules.isValidExactRange(start!, end!, now);

  bool whenReady(DateTime now) => dateMode == OutingDateMode.rough ? OutingRules.isValidWindowMonths(months) : rangeValid(now);

  OutingWhen? get when => dateMode == OutingDateMode.rough
      ? OutingRough(months: months)
      : (start != null && end != null ? OutingExact(start: start!, end: end!) : null);

  /// The pre-written About (COPY section 2 templates).
  String autoAbout() {
    if (isRide) {
      final d = eventDate;
      final m = eventMinutes;
      return CreateStrings.aboutRide(city?.name ?? '', d == null ? '' : CreateFormats.day(d), m == null ? '' : CreateFormats.time(m), seats, joinGender);
    }
    if (isEvent) {
      final d = eventDate;
      final m = eventMinutes;
      return OutingStrings.aboutEvent(
        title.trim(),
        d == null ? '' : CreateFormats.day(d),
        m == null ? '' : CreateFormats.time(m),
        city?.name ?? '',
        seats,
        joinGender,
      );
    }
    final c = city?.name ?? '';
    if (dateMode == OutingDateMode.exact && start != null && end != null) {
      return OutingStrings.aboutExact(c, CreateFormats.range(start!, end!), seats, joinGender);
    }
    return OutingStrings.aboutRough(c, months, seats, joinGender);
  }

  Map<String, dynamic> toStore() => {
        'v': 1,
        'clientTripId': clientTripId,
        'kind': kind.wire,
        'step': step,
        'city': city?.toJson(),
        if (spot != null) 'spot': {'spotId': spot!.spotId, 'name': spot!.name},
        'title': title,
        'titleEdited': titleEdited,
        'dateMode': dateMode.name,
        'start': BuddyJson.dateText(start),
        'end': BuddyJson.dateText(end),
        'months': months,
        'eventDate': BuddyJson.dateText(eventDate),
        'eventMinutes': eventMinutes,
        'seats': seats,
        'joinGender': joinGender.wire,
        'visibility': visibility?.wire,
        'about': about,
        'aboutEdited': aboutEdited,
        'usedChips': usedChips,
        if (isRide) ...{
          'meetPlace': meetPlace,
          'meetArea': meetArea,
          'meetState': meetState,
          'meetPoint': meetPoint?.toJson(),
          'meetLandmark': meetLandmark,
        },
      };

  /// A stored draft of another kind, an unknown version or a broken map gives null (a fresh draft is used).
  static OutingDraft? fromStore(Map<String, dynamic>? j, OutingKind kind) {
    if (j == null || BuddyJson.integer(j['v']) != 1 || ItemKind.parse(j['kind']) != kind) return null;
    final id = BuddyJson.str(j['clientTripId']);
    if (id.isEmpty) return null;
    final c = BuddyJson.mapOrNull(j['city']);
    final vis = j['visibility'];
    final seats = BuddyJson.integer(j['seats'], defaultSeats(kind));
    final minutes = BuddyJson.intOrNull(j['eventMinutes']);
    final meetPlace = BuddyJson.str(j['meetPlace']);
    final rawPoint = GeoPoint.fromJson(j['meetPoint']);
    final meetPoint = rawPoint != null && RideMeetRules.inIndia(rawPoint) ? rawPoint : null;
    return OutingDraft(
      clientTripId: id,
      kind: kind,
      step: BuddyJson.integer(j['step']),
      // An old event draft holds the gate's city and a spot venue (`place`): that city was never picked.
      city: c == null || (kind == OutingKind.event && j.containsKey('place')) ? null : OutingCity.fromJson(c),
      spot: kind.hasDestination && c != null ? OutingSpot.fromJson(j['spot']) : null,
      title: BuddyJson.str(j['title']),
      titleEdited: BuddyJson.boolean(j['titleEdited']),
      dateMode: j['dateMode'] == OutingDateMode.exact.name ? OutingDateMode.exact : OutingDateMode.rough,
      start: BuddyJson.date(j['start']),
      end: BuddyJson.date(j['end']),
      months: BuddyJson.integer(j['months'], OutingRules.windowMonthsDefault).clamp(OutingRules.windowMonthsMin, OutingRules.windowMonthsMax),
      eventDate: BuddyJson.date(j['eventDate']),
      eventMinutes: minutes == null || minutes < 0 || minutes >= 24 * 60 ? null : minutes,
      seats: OutingRules.isValidSeats(seats) ? seats : defaultSeats(kind),
      joinGender: JoinGender.parse(j['joinGender']),
      visibility: vis is String && OutingRules.visibilities.contains(vis) ? OutingVisibility.parse(vis) : OutingVisibility.public,
      about: BuddyJson.str(j['about']),
      aboutEdited: BuddyJson.boolean(j['aboutEdited']),
      usedChips: BuddyJson.strings(j['usedChips']),
      meetPlace: kind == OutingKind.ride && meetPoint != null && meetPlace.isNotEmpty ? meetPlace : null,
      meetArea: BuddyJson.strOrNull(j['meetArea']),
      meetState: BuddyJson.strOrNull(j['meetState']),
      meetPoint: kind == OutingKind.ride && meetPlace.isNotEmpty ? meetPoint : null,
      meetLandmark: kind == OutingKind.ride ? BuddyJson.str(j['meetLandmark']) : '',
    );
  }
}

abstract final class CreateFormats {
  static const List<String> _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static String month(int m) => _months[(m - 1).clamp(0, 11)];

  /// "Dec 6".
  static String day(DateTime d) => '${month(d.month)} ${d.day}';

  /// "11 Dec" (the R3 note).
  static String dayFirst(DateTime d) => '${d.day} ${month(d.month)}';

  /// "Dec 6 – Dec 8"; one day reads "Dec 6".
  static String range(DateTime s, DateTime e) {
    final a = DateTime(s.year, s.month, s.day);
    final b = DateTime(e.year, e.month, e.day);
    return a == b ? day(a) : '${day(a)} – ${day(b)}';
  }

  /// Minutes of the day -> "6:00 PM".
  static String time(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
  }
}
