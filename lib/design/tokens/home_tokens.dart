import 'package:flutter/material.dart';

import 'design_colors.dart';
import 'design_scale.dart';

/// Round header buttons: the tab header's own size, in real dp (never DS scaled).
abstract final class HeaderButton3D {
  static const double size = 46;
  static const double art = 28;
}

abstract final class ControlSizes {
  static const double chip = 36;
  static const double smallPill = 40;
}

abstract final class ApprovedShadows {
  static List<BoxShadow> coloured(Color own) =>
      DS.shadows([BoxShadow(color: own.withValues(alpha: 0.54), offset: const Offset(1.1, 4), blurRadius: 8)]);

  static List<BoxShadow> get white => DS.shadows(const [BoxShadow(color: Color(0x2E3A5160), offset: Offset(1.1, 1.1), blurRadius: 10)]);
}

class BrightPair {
  const BrightPair(this.start, this.end);

  final Color start;
  final Color end;

  LinearGradient get gradient => LinearGradient(colors: [start, end], begin: Alignment.topLeft, end: Alignment.bottomRight);
  List<BoxShadow> get shadow => ApprovedShadows.coloured(end);
}

abstract final class BrightCard {
  static const List<BrightPair> pairs = [
    BrightPair(Color(0xFF6FCF97), Color(0xFF34A86A)),
    BrightPair(Color(0xFFF78FB3), Color(0xFFE8618C)),
    BrightPair(Color(0xFF7FA6F5), Color(0xFF4C7BE0)),
    BrightPair(Color(0xFFFFC07A), Color(0xFFF59542)),
  ];

  static BrightPair at(int index) => pairs[index % pairs.length];

  static BrightPair of(String seed) {
    var h = 0;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return at(h);
  }

  static List<Shadow> get nameShadow => [Shadow(color: const Color(0x40000000), offset: DS.shadowOffset(const Offset(0, 1)), blurRadius: DS.shadowBlur(3))];

  static const Color pillFill = Color(0x33000000);
  static const Color initialInk = Color(0xD9FFFFFF);

  static const Color skin = Color(0xFFF2C6A5);
  static const Color hair = Color(0xFF4A3528);
  static const Color shoulders = Color(0xCCFFFFFF);
}

class PersonTint {
  const PersonTint(this.start, this.end, this.ink);

  final Color start;
  final Color end;
  final Color ink;

  LinearGradient get gradient => LinearGradient(colors: [start, end], begin: Alignment.topLeft, end: Alignment.bottomRight);

  static const List<PersonTint> all = [
    PersonTint(DesignColors.brandTint, DesignColors.brandLine, DesignColors.brandNavy),
    PersonTint(Color(0xFFFFF0E6), Color(0xFFFFD3B8), Color(0xFF8A3B12)),
    PersonTint(Color(0xFFE6F6E8), Color(0xFFBFE5C6), Color(0xFF1B5E20)),
    PersonTint(Color(0xFFFFF4DD), Color(0xFFFFDDA0), Color(0xFF6B3A00)),
  ];

  static const Color pillFill = Color(0xF0FFFFFF);
  static const Color pillInk = Color(0xFF17262A);
  static const Color slab = Color(0x61374196);
  static const Color soft = Color(0x4D1E286E);

  static PersonTint of(String seed) {
    var h = 0;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return all[h % all.length];
  }
}

class MountainPalette {
  const MountainPalette({
    required this.skyTop,
    required this.skyBottom,
    required this.far,
    required this.mid,
    required this.near,
    this.sunX = 290,
  });

  final Color skyTop;
  final Color skyBottom;
  final Color far;
  final Color mid;
  final Color near;
  final double sunX;

  static const Color sun = Color(0xFFFFE7B0);
  static const Color snow = Color(0xD9FFFFFF);

  static const List<MountainPalette> all = [
    MountainPalette(skyTop: Color(0xFF7FB2F0), skyBottom: Color(0xFFF7D9C4), far: Color(0xFF7A86B8), mid: Color(0xFF3F6C8E), near: Color(0xFF1F4B5E)),
    MountainPalette(skyTop: Color(0xFF2F5FB3), skyBottom: Color(0xFFA9CFF5), far: Color(0xFF6F7FA8), mid: Color(0xFF2E6B5A), near: Color(0xFF17463B), sunX: 70),
    MountainPalette(skyTop: Color(0xFFF29A6B), skyBottom: Color(0xFFFCE3B5), far: Color(0xFF9A6F8E), mid: Color(0xFF6B4E71), near: Color(0xFF3C2F52), sunX: 250),
    MountainPalette(skyTop: Color(0xFF58B7B0), skyBottom: Color(0xFFDDF3E4), far: Color(0xFF5C8C9A), mid: Color(0xFF2F7A63), near: Color(0xFF195043), sunX: 200),
  ];

  static MountainPalette at(int index) => all[index % all.length];

  static MountainPalette of(String seed) {
    var h = 0;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return at(h);
  }
}

abstract final class BlueHeaderLook {
  static const Color deep = Color(0xFF0F2159);
  static const LinearGradient base = LinearGradient(
    begin: Alignment(-0.36, -1),
    end: Alignment(0.36, 1),
    colors: [DesignColors.brandNavy, deep],
  );
  static const RadialGradient glow = RadialGradient(
    center: Alignment(0.7, -0.6),
    radius: 1.2,
    colors: [DesignColors.brandRoyal, Color(0x002F6FE0)],
  );
  static const Color line = Color(0xE6FFFFFF);
  static const double sheetRadius = 30;
}
