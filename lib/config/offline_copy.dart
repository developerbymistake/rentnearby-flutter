import 'package:get/get.dart';

// Tabs that hold a saved copy to show while offline; the offline gate lets them through.
abstract final class OfflineCopy {
  static final RxSet<int> _tabs = <int>{}.obs;

  static void set(int tab, bool has) {
    if (has == _tabs.contains(tab)) return;
    has ? _tabs.add(tab) : _tabs.remove(tab);
  }

  static bool has(int tab) => _tabs.contains(tab);

  static void clear() => _tabs.clear();
}
