import 'package:uuid/uuid.dart';

import '../../buddy/shared/buddy_json.dart';
import '../models/outing_models.dart';
import '../models/outing_places.dart';
import '../models/outing_requests.dart';
import '../outing_rules.dart';
import '../outing_strings.dart';

enum OutingDateMode { exact, rough }

/// The event place picked in E2: a city spot or a searched place, with the signed ref once resolved.
class EventPlaceDraft {
  const EventPlaceDraft({
    required this.name,
    this.detail = '',
    this.spotId,
    required this.latitude,
    required this.longitude,
    this.imageUrl,
    this.placeRef,
    this.expiresAt,
  });

  final String name;
  final String detail;
  final String? spotId;
  final double latitude;
  final double longitude;
  final String? imageUrl;
  final String? placeRef;
  final DateTime? expiresAt;

  String get id => spotId ?? '${latitude.toStringAsFixed(5)},${longitude.toStringAsFixed(5)}';

  bool usableAt(DateTime now) => placeRef != null && (expiresAt == null || expiresAt!.isAfter(now.toUtc().add(const Duration(minutes: 1))));

  ResolvePlaceBody body(int cityKey) => spotId != null
      ? ResolvePlaceBody.spot(cityKey: cityKey, spotId: spotId!)
      : ResolvePlaceBody.search(cityKey: cityKey, name: name, latitude: latitude, longitude: longitude);

  EventPlaceDraft withRef(PlaceRef r) => EventPlaceDraft(
        name: r.name.isEmpty ? name : r.name,
        detail: r.detail.isEmpty ? detail : r.detail,
        spotId: spotId,
        latitude: latitude,
        longitude: longitude,
        imageUrl: imageUrl,
        placeRef: r.placeRef,
        expiresAt: r.expiresAt,
      );

  Map<String, dynamic> toStore() => {
        'name': name,
        'detail': detail,
        'spotId': spotId,
        'latitude': latitude,
        'longitude': longitude,
        'imageUrl': imageUrl,
        'placeRef': placeRef,
        'expiresAt': BuddyJson.timeText(expiresAt),
      };

  static EventPlaceDraft? fromStore(Object? raw) {
    final j = BuddyJson.mapOrNull(raw);
    if (j == null) return null;
    final lat = BuddyJson.doubleOrNull(j['latitude']);
    final lng = BuddyJson.doubleOrNull(j['longitude']);
    final name = BuddyJson.str(j['name']);
    if (lat == null || lng == null || name.isEmpty) return null;
    return EventPlaceDraft(
      name: name,
      detail: BuddyJson.str(j['detail']),
      spotId: BuddyJson.strOrNull(j['spotId']),
      latitude: lat,
      longitude: lng,
      imageUrl: BuddyJson.strOrNull(j['imageUrl']),
      placeRef: BuddyJson.strOrNull(j['placeRef']),
      expiresAt: BuddyJson.time(j['expiresAt']),
    );
  }
}

/// Immutable create draft (plan or event). Live text never sits here while typing: the shell commits the name and About
/// controllers on step change, blur or 500 ms idle. One [clientTripId] per draft, kept across retries and restarts.
class OutingDraft {
  const OutingDraft({
    required this.clientTripId,
    required this.kind,
    this.step = 0,
    this.city,
    this.title = '',
    this.titleEdited = false,
    this.dateMode = OutingDateMode.rough,
    this.start,
    this.end,
    this.months = OutingRules.windowMonthsDefault,
    this.eventDate,
    this.eventMinutes,
    this.place,
    required this.seats,
    this.joinGender = JoinGender.anyone,
    this.visibility,
    this.about = '',
    this.aboutEdited = false,
    this.usedChips = const [],
  });

  factory OutingDraft.fresh(OutingKind kind, {String? clientTripId}) =>
      OutingDraft(clientTripId: clientTripId ?? const Uuid().v4(), kind: kind, seats: defaultSeats(kind));

  static int defaultSeats(OutingKind kind) => kind == OutingKind.event ? 20 : 6;

  final String clientTripId;
  final OutingKind kind;
  final int step;

  /// Plan: the picked city. Event: the city of the location gate.
  final OutingCity? city;
  final String title;
  final bool titleEdited;
  final OutingDateMode dateMode;
  final DateTime? start;
  final DateTime? end;
  final int months;
  final DateTime? eventDate;
  final int? eventMinutes;
  final EventPlaceDraft? place;
  final int seats;
  final JoinGender joinGender;
  final OutingVisibility? visibility;
  final String about;
  final bool aboutEdited;
  final List<String> usedChips;

  bool get isEvent => kind == OutingKind.event;

  String get autoTitle => !isEvent && city != null ? '${city!.name} trip' : '';

  OutingDraft copyWith({
    int? step,
    OutingCity? city,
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
    EventPlaceDraft? place,
    bool clearPlace = false,
    int? seats,
    JoinGender? joinGender,
    OutingVisibility? visibility,
    String? about,
    bool? aboutEdited,
    List<String>? usedChips,
  }) =>
      OutingDraft(
        clientTripId: clientTripId,
        kind: kind,
        step: step ?? this.step,
        city: city ?? this.city,
        title: title ?? this.title,
        titleEdited: titleEdited ?? this.titleEdited,
        dateMode: dateMode ?? this.dateMode,
        start: clearRange ? null : (start ?? this.start),
        end: clearRange ? null : (end ?? this.end),
        months: months ?? this.months,
        eventDate: clearEventTime ? null : (eventDate ?? this.eventDate),
        eventMinutes: clearEventTime ? null : (eventMinutes ?? this.eventMinutes),
        place: clearPlace ? null : (place ?? this.place),
        seats: seats ?? this.seats,
        joinGender: joinGender ?? this.joinGender,
        visibility: visibility ?? this.visibility,
        about: about ?? this.about,
        aboutEdited: aboutEdited ?? this.aboutEdited,
        usedChips: usedChips ?? this.usedChips,
      );

  bool rangeValid(DateTime now) => start != null && end != null && OutingRules.isValidExactRange(start!, end!, now);

  bool whenReady(DateTime now) => dateMode == OutingDateMode.rough ? OutingRules.isValidWindowMonths(months) : rangeValid(now);

  OutingWhen? get when => dateMode == OutingDateMode.rough
      ? OutingRough(months: months)
      : (start != null && end != null ? OutingExact(start: start!, end: end!) : null);

  /// The pre-written About (COPY section 2 templates).
  String autoAbout() {
    if (isEvent) {
      final d = eventDate;
      final m = eventMinutes;
      return OutingStrings.aboutEvent(
        title.trim(),
        d == null ? '' : CreateFormats.day(d),
        m == null ? '' : CreateFormats.time(m),
        place?.name ?? '',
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
        'title': title,
        'titleEdited': titleEdited,
        'dateMode': dateMode.name,
        'start': BuddyJson.dateText(start),
        'end': BuddyJson.dateText(end),
        'months': months,
        'eventDate': BuddyJson.dateText(eventDate),
        'eventMinutes': eventMinutes,
        'place': place?.toStore(),
        'seats': seats,
        'joinGender': joinGender.wire,
        'visibility': visibility?.wire,
        'about': about,
        'aboutEdited': aboutEdited,
        'usedChips': usedChips,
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
    return OutingDraft(
      clientTripId: id,
      kind: kind,
      step: BuddyJson.integer(j['step']),
      city: c == null ? null : OutingCity.fromJson(c),
      title: BuddyJson.str(j['title']),
      titleEdited: BuddyJson.boolean(j['titleEdited']),
      dateMode: j['dateMode'] == OutingDateMode.exact.name ? OutingDateMode.exact : OutingDateMode.rough,
      start: BuddyJson.date(j['start']),
      end: BuddyJson.date(j['end']),
      months: BuddyJson.integer(j['months'], OutingRules.windowMonthsDefault).clamp(OutingRules.windowMonthsMin, OutingRules.windowMonthsMax),
      eventDate: BuddyJson.date(j['eventDate']),
      eventMinutes: minutes == null || minutes < 0 || minutes >= 24 * 60 ? null : minutes,
      place: EventPlaceDraft.fromStore(j['place']),
      seats: OutingRules.isValidSeats(seats) ? seats : defaultSeats(kind),
      joinGender: JoinGender.parse(j['joinGender']),
      visibility: vis is String && OutingRules.visibilities.contains(vis) ? OutingVisibility.parse(vis) : null,
      about: BuddyJson.str(j['about']),
      aboutEdited: BuddyJson.boolean(j['aboutEdited']),
      usedChips: BuddyJson.strings(j['usedChips']),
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
