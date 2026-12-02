# Explore kit seams (XA-KIT, 2026-12-02)

Public names other lanes import. Contract: `Buddy_resume/trip_simple/arch_explore/EXPLORE_ARCH.md` section 4. Paths under `lib/features/`.

## Models (`explore/models/explore_models.dart`)
- `PersonCard extends PersonLite` (`PersonCard.fromJson(j)`, `PersonCard.of(PersonLite p, {cardPhotoUrl})`, `cardPhotoUrl`, `photo` = `cardPhotoUrl ?? photoUrl`).
- `PersonGoing extends PersonCard` (`PersonGoing.fromJson(j)`, `when` = `OutingWhen`; no trip id).
- `Destination {cityKey, name, state, imageUrl, coverUrl, activePlans}`, `Destination.fromJson`, `Destination.listOf(j)` (= `DestinationsDto.items`), `toTileCity()` -> `TripCityModel` for `TripCityTile` (display only).
- `DistrictRef {id, name}`, `DistrictRef.fromJson(raw)` (null when absent).
- `ExploreHome {travellers, trending, upcoming, destinations}`, `isEmpty`, `ExploreHome.fromJson`.
- `PeopleGoing {items: List<PersonGoing>, lockedCount, nextCursor}`.
- `NearState {open, locked}`; `NearPeople {state, items: List<PersonCard>, lockedCount, more}`, `isOpen`.
- `HappeningHome {district, own, people: NearPeople, events: OutingPageOf<Outing>}`.
- Enums (wire values): `FeedSort {newest 'new', start, popular}`, `PeopleSort {active, distance}`, `PeopleActive {today, week, month}`, `PeopleGender {male 'M', female 'F'}`.
- Plan and event cards are the existing `Outing` (`Outing.parse`).

## Repository (`outings/data/outing_repository.dart`, the ONE API class; same `OutingResult` and `outing_errors.dart` mapping)
- `feed({OutingKind? kind, bool all = false, int? cityKey, String? who, bool? near, String? cursor, int? limit, FeedSort? sort, DateTime? from, DateTime? to, String? districtId, bool force})`: `all: true` sends `kind=all` (kind must be null); dates as `yyyy-MM-dd`; an old call sends exactly today's query.
- `exploreHome({force})` -> `ExploreHome` (`GET /trips/explore`, ETag).
- `destinations({int? limit, force})` -> `List<Destination>`.
- `peopleGoing({required int cityKey, from, to, PeopleSort? sort, PeopleActive? active, PeopleGender? gender, int? ageMin, int? ageMax, force})` -> `PeopleGoing`. Never send an advanced value while `itemLimits.peopleSearch` is off.
- `happening({int? cityKey, force})` -> `HappeningHome` (null = own district).
- `peopleNear({int? cityKey, String? cursor, int? limit, force})` -> `OutingPageOf<PersonCard>`.
- Paths: `OutingPaths.explore`, `.destinations`, `.happening`, `.people`, `.peopleNear`.
- Failures: 403 -> `OutingPlusRequired(data.feature)`; 409 `LocationRequired` -> `OutingPlaceRefused` with `type == OutingErrorTypes.locationRequired`; 429 -> `OutingRateLimited`; `InvalidArea` -> `OutingUnknown(type: 'InvalidArea')`; connection -> `OutingOffline`.

## Navigation (`explore/explore_route_names.dart`, `explore/explore_nav.dart`)
- `ExploreRouteNames.search '/explore-search'`, `.place '/explore-place'`, `.results '/explore-results'`, `.cityPlans '/city-plans'`, `.plans '/explore-plans'`, `.destinations '/explore-destinations'`, `.peopleNear '/people-near'`; `.all`; `.travellerOnly`.
- `ExploreRouteArgs.mode`, `.cityKey`, `.cityName`, `.from`, `.to` (dates as `DateTime`, memory only).
- `ExplorePlansMode {trending, upcoming}` (`parse`, default upcoming).
- `ExploreNav.openSearch()`, `openPlace()` (pops with a `TripCityModel` or null), `openResults({required cityKey, required cityName, from, to})`, `openCityPlans({required cityKey, required cityName})`, `openPlans(ExplorePlansMode)`, `openDestinations()`, `openPeopleNear({int? cityKey})`.
- Readers: `ExploreNav.args([raw])`, `modeOf`, `cityKeyOf`, `cityOf` -> `ExploreCityArg {cityKey, name}` or null, `fromOf`, `toOf`.

## People widgets (`people/`)
- `PeopleStrings` (`people_strings.dart`): `recommendedTitle`, `nearTitle`, `nearLockedLine`, `goingTo(city)`, `noOneGoing`, `activeToday`, `activeThisWeek`, `activeLabel(wire)`, `lockedCardLabel`, S10 labels (`refineSearch`, `location`, `date`, `advancedFilters`, `unlockFilters`, `unlockFiltersLine`, `sortBy`, `nearestFirst`, `lastActive`, `today`, `last7Days`, `thisMonth`, `gender`, `all`, `male`, `female`, `age`, `agePlus`, `applyFilters`, `reset`). "Get Plus" = `ItemLimitStrings.getPlus`.
- `PortraitSize {rail (1.43), grid (1.40)}`.
- `PersonPortraitCard({required PersonCard person, required double width, PortraitSize size = rail, String? whenLine, VoidCallback? onTap})`; sizes itself to `width` x `PersonPortraitCard.heightOf(context, width, {size, withWhen})` (use the same helper for rail extents and `SliverGrid` `mainAxisExtent`); tap default `SocialNav.openTraveller`.
- `LockedPersonCard({required String seed, double? width, double? height, double radius = 26, double lockSize = 58, String? bottomLine, String? label})`; null width/height = fill the parent. Seed = an index, never a user id. Rail H1b: `radius: 20, lockSize: 52`; grid S9: `radius: 17, lockSize: 52`.

## Explore widgets (`explore/widgets/rail_chevron.dart`)
- `RailChevron({required String title, required VoidCallback onTap})` for `TitleRow3D(trailing:)`; semantics `RailChevron.label(title)` = "More <title>".
- `ExploreLook.activeDot` (green dot of the pill and of the destination tile).

## Opt-in parameters on existing widgets (defaults = old behaviour)
- `FeedCard({..., double? coverHeight, double? width})` (logical px, pass `DS.s(168)`), `FeedCard.heightOf(context, outing, {required width, coverHeight})`, `FeedCard.placeOf`, `FeedCard.chipsOf`; `FeedCardFrame({..., double? coverHeight})`, `FeedCardFrame.heightOf(...)`, `titleStyle`, `lineStyle`, `chipStyle(ink)`.
- `TripCityTile({..., int? activePlans})` (hub card: green dot "N active plans" instead of the state line and spot count), `TripCityTile.activePlansLabel(n)`.
- `TripPopularRail({..., List<PopularRailCity>? cities, void Function(TripCityModel)? onTileTap, Widget? trailing, String? title})`; `typedef PopularRailCity = ({TripCityModel city, int activePlans})`. With `cities` no catalog load and no text link.

## Plus (`plan_limits/`)
- `PlusFeatures.peopleSearch = 'peopleSearch'` (in `PlusFeatures.all`), `SeekerPlanKeys.peopleSearch = 'SeekerPeopleSearch'`, `SeekerItemLimits.peopleSearch` (from `/social/me.limits.peopleSearch`), `ItemLimitStrings.featureLine('peopleSearch')`, `ItemLimitStrings.rowPeopleSearch` (Plans & Billing row).
- `PlusGate.show(context, feature, {data, title, line, String? art, bool single = false})`; `single` drops the second button except for held / paused accounts; `PlusGate.viewFor(base, {title, line, art, single})`.
- T1: `PlusGate.show(context, PlusFeatures.travelMode, art: ListingArt.airplane, title: ..., line: ..., single: true)`. Locked people (Z30): `PlusGate.show(context, PlusFeatures.nearMe, line: PeopleStrings.nearLockedLine)`.
