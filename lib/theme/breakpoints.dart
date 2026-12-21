import 'package:flutter/widgets.dart';

/// Decides between the phone layout and the tablet / landscape layout.
/// It is the rule the game screens already used for the 2x2 answer grid,
/// now in one place.
abstract final class Breakpoints {
  /// Width, in logical pixels, from which a screen counts as wide.
  static const double wideWidth = 600;

  static bool isWideSize(Size size, Orientation orientation) {
    return orientation == Orientation.landscape || size.width >= wideWidth;
  }

  /// True on tablets and in landscape.
  static bool isWide(BuildContext context) {
    return isWideSize(
      MediaQuery.sizeOf(context),
      MediaQuery.orientationOf(context),
    );
  }
}
