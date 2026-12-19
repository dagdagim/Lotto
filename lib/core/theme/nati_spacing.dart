import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Disciplined 4/8dp spacing tokens.
abstract final class NatiSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  static const double minTouchTargetAndroid = 48;
  static const double minTouchTargetIos = 44;

  static double minTouchTarget(TargetPlatform platform) {
    return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS
        ? minTouchTargetIos
        : minTouchTargetAndroid;
  }

  static double pageHorizontalPadding(double width) {
    if (width >= 900) return 32;
    if (width >= 600) return 24;
    return 16;
  }

  static bool isTablet(double width) => width >= 600;
  static bool isExpanded(double width) => width >= 900;

  static double maxContentWidth(double width) {
    if (width >= 1200) return 1120;
    if (width >= 900) return 960;
    return width;
  }

  /// Two-column showcase grid on mobile (>= 340dp) and 3 columns on desktop/tablet.
  static int catalogGridColumns(double width) {
    if (width >= 960) return 4;
    if (width >= 640) return 3;
    if (width >= 330) return 2;
    return 1;
  }

  static int gridColumns(double width) {
    if (width >= 1040) return 3;
    if (width >= 600) return 2;
    return 1;
  }
}

/// Corner radius scale — deliberately tighter than the usual pill-everything
/// look so cards read as printed catalogue plates.
abstract final class NatiRadii {
  static const double xs = 6;
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 22;
  static const double pill = 999;

  static const BorderRadius borderXs = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius borderSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius borderMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius borderLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius borderXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius borderPill = BorderRadius.all(
    Radius.circular(pill),
  );
}

/// Standardized icon sizes.
abstract final class NatiIconSizes {
  static const double xs = 14;
  static const double sm = 18;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 32;
}

/// Shared motion duration & curve tokens respecting reduced-motion settings.
abstract final class NatiMotion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 360);
  static const Curve enterCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeInCubic;

  static Duration effectiveDuration(BuildContext context, Duration desired) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Duration.zero;
    }
    return desired;
  }

  static bool isReducedMotion(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context);
  }
}

/// Soft ambient shadow scale replacing heavy outlines on editorial surfaces.
abstract final class NatiElevation {
  static List<BoxShadow> softCard(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ];
    }
    return const [
      BoxShadow(color: Color(0x0A2A2212), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x0F2A2212), blurRadius: 16, offset: Offset(0, 8)),
    ];
  }

  static List<BoxShadow> floatingDock(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const [
        BoxShadow(
          color: Color(0x66000000),
          blurRadius: 28,
          offset: Offset(0, 10),
        ),
      ];
    }
    return const [
      BoxShadow(
        color: Color(0x1C2A2212),
        blurRadius: 28,
        offset: Offset(0, 10),
      ),
    ];
  }

  static List<BoxShadow> floatingBar(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 16,
          offset: Offset(0, -4),
        ),
      ];
    }
    return const [
      BoxShadow(
        color: Color(0x122A2212),
        blurRadius: 18,
        offset: Offset(0, -4),
      ),
    ];
  }

  static double get platformTouchMin =>
      defaultTargetPlatform == TargetPlatform.iOS ? 44 : 48;
}
