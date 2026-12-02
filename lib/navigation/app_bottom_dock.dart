import 'package:flutter/material.dart';

class AppBottomDock extends StatelessWidget {
  const AppBottomDock({super.key, this.banner, required this.nav});

  final Widget? banner;
  final Widget nav;

  @override
  Widget build(BuildContext context) {
    final b = banner;
    return b == null ? nav : Column(mainAxisSize: MainAxisSize.min, children: [b, nav]);
  }
}
