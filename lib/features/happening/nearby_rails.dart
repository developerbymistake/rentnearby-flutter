import '../../design/design.dart';
import '../../models/browse_item.dart';
import '../../models/card_fact.dart';
import '../../services/api_service.dart';
import '../nearby/card_strings.dart';
import '../nearby/data/nearby_repository_base.dart';
import '../outings/models/outing_models.dart';
import '../stay/guest/v2/stay_feed_item.dart';
import '../taxi/guest/taxi_card.dart';
import '../taxi/guest/v2/taxi_feed_repository.dart';
import 'happening_strings.dart';

enum NearKind { taxi, stay }

enum NearRailState { loading, ready, failed, hidden }

class NearRail {
  const NearRail({this.state = NearRailState.loading, this.items = const [], this.query});

  final NearRailState state;
  final List<NearListing> items;

  final String? query;
}

class NearListing {
  const NearListing({
    required this.kind,
    required this.id,
    required this.title,
    required this.art,
    this.place = '',
    this.tag = '',
    this.facts = const [],
    this.thumbnailUrl,
    this.priceCaption = '',
    this.priceValue = '',
    this.priceUnit = '',
    this.noPriceLabel,
    this.featured = false,
  });

  final NearKind kind;
  final String id;
  final String title;
  final String art;
  final String place;
  final String tag;
  final List<CardFact> facts;
  final String? thumbnailUrl;
  final String priceCaption;
  final String priceValue;
  final String priceUnit;
  final String? noPriceLabel;
  final bool featured;

  factory NearListing.taxi(TaxiFeedItem f) {
    final t = f.item;
    final rate = t.localDayRate;
    return NearListing(
      kind: NearKind.taxi,
      id: t.id,
      title: t.driverName,
      art: TaxiVehicleIcon.assetFor(t.vehicleTypeName),
      place: t.locality,
      tag: TaxiCard.vehicleLine(t),
      facts: [if (rate != null && t.localDayKm != null) CardFact('${t.localDayKm} ${HappeningStrings.kmPerDay}')],
      thumbnailUrl: t.displayPhotoUrl,
      priceValue: rate == null ? '' : BrowseItem.inr(rate),
      priceUnit: rate == null ? '' : HappeningStrings.perDay,
      noPriceLabel: rate == null ? CardStrings.askForFare : null,
      featured: t.isFeatured,
    );
  }

  factory NearListing.stay(StayFeedItem s) {
    final b = s.item;
    final type = s.typeName ?? '';
    final price = s.offer?.offerPerNight ?? s.minPrice;
    return NearListing(
      kind: NearKind.stay,
      id: b.id,
      title: b.title,
      art: TravelIcon.stay,
      place: s.cityName ?? '',
      tag: type,
      facts: b.facts.skip(type.isEmpty ? 0 : 1).toList(),
      thumbnailUrl: b.thumbnailUrl,
      priceCaption: price == null ? '' : CardStrings.from,
      priceValue: price == null ? '' : BrowseItem.inr(price),
      priceUnit: price == null ? '' : CardStrings.perNight,
      noPriceLabel: price == null ? CardStrings.onRequest : null,
      featured: b.isFeatured,
    );
  }
}

class NearbyRailsRepository {
  const NearbyRailsRepository();

  static NearbyRailsRepository instance = const NearbyRailsRepository();

  static const int max = 5;

  Future<Map<String, dynamic>> get(String path, Map<String, dynamic> params) => ApiService.get(path, params: params);

  Future<List<NearListing>> load(NearKind kind, {required String districtId, GeoPoint? point}) async {
    final base = kind == NearKind.taxi ? '/taxis' : '/stays';
    final res = await get('$base/${point == null ? 'browse' : 'feed'}', {
      'districtId': districtId,
      if (point != null) ...{'lat': point.latitude, 'lng': point.longitude},
      'pageSize': max,
    });
    final page = NearbyRepositoryBase.pageFromResponse<NearListing>(
      res,
      kind == NearKind.taxi ? (j) => NearListing.taxi(TaxiFeedItem.fromJson(j)) : (j) => NearListing.stay(StayFeedItem.fromJson(j)),
    );
    final seen = <String>{};
    return [...page.featured, ...page.items].where((e) => seen.add(e.id)).take(max).toList();
  }
}
