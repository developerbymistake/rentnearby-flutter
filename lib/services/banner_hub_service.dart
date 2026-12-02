import 'package:get/get.dart';
import '../controllers/banner_controller.dart';
import 'hub_link.dart';

/// District banner facade over the one socket: the district is joined by the hub method `JoinDistrict` (no query
/// string, one district per connection) and joined again after every reconnect.
class BannerHubService extends GetxService {
  BannerHubService({HubLink? link}) : _link = link ?? HubLink.instance;

  static BannerHubService get to => Get.find();

  static const String joinDistrictMethod = 'JoinDistrict';

  final HubLink _link;
  String? _currentDistrictId;
  bool _joined = false;

  @override
  void onInit() {
    super.onInit();
    _link.on('BannerActivated', _onActivated);
    _link.on('BannerDeactivated', _onDeactivated);
    _link.addConnectedListener(_rejoin);
    _link.addRevalidateListener(_revalidate);
  }

  @override
  void onClose() {
    _link.off('BannerActivated', _onActivated);
    _link.off('BannerDeactivated', _onDeactivated);
    _link.removeConnectedListener(_rejoin);
    _link.removeRevalidateListener(_revalidate);
    super.onClose();
  }

  BannerController? get _banner => Get.isRegistered<BannerController>() ? Get.find<BannerController>() : null;

  void _onActivated(List<Object?>? args) {
    if (args == null || args.isEmpty || args[0] is! Map) return;
    try {
      _banner?.applyFromPush(Map<String, dynamic>.from(args[0] as Map));
    } catch (_) {}
  }

  void _onDeactivated(List<Object?>? _) => _banner?.activeBanner.value = null;

  Future<void> _rejoin() async {
    final id = _currentDistrictId;
    if (id == null) return;
    await _link.invoke(joinDistrictMethod, [id]);
    _joined = _link.isConnected;
  }

  void _revalidate() {
    final id = _currentDistrictId;
    if (id != null) _banner?.checkBanner(id);
  }

  Future<void> connectForDistrict(String districtId) async {
    if (_currentDistrictId == districtId && _joined && _link.isConnected) return;
    _currentDistrictId = districtId;
    _joined = false;
    await _link.connect();
    if (_link.isConnected) {
      await _rejoin();
    } else {
      await _banner?.checkBanner(districtId);
    }
  }

  /// Logout / forced 401 only (the socket is shared; a district change never tears it down).
  Future<void> disconnect() async {
    _currentDistrictId = null;
    _joined = false;
    await _link.disconnect();
  }
}
