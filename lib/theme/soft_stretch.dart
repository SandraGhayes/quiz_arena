import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Android's stretch at the end of a list, toned down.
///
/// Flutter's own version adds what is left of one pull onto the next, so many
/// quick pulls (a touchpad on the emulator) stretch the screen far out of
/// shape. This one never goes past [SoftStretchIndicator.maxStretch].
class SoftStretchScrollBehavior extends MaterialScrollBehavior {
  const SoftStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    // Only Android stretches; the other platforms keep their own behaviour.
    if (getPlatform(context) != TargetPlatform.android) {
      return super.buildOverscrollIndicator(context, child, details);
    }
    return SoftStretchIndicator(axisDirection: details.direction, child: child);
  }
}

class SoftStretchIndicator extends StatefulWidget {
  /// The most a list stretches, as a share of its size. Flutter's single pull
  /// reaches about 0.03. Change this to make the effect stronger or weaker.
  static const double maxStretch = 0.012;

  final AxisDirection axisDirection;
  final Widget child;

  const SoftStretchIndicator({
    super.key,
    required this.axisDirection,
    required this.child,
  });

  @override
  State<SoftStretchIndicator> createState() => _SoftStretchIndicatorState();
}

class _SoftStretchIndicatorState extends State<SoftStretchIndicator>
    with SingleTickerProviderStateMixin {
  static const Duration _releaseTime = Duration(milliseconds: 250);

  /// How far past the end the list is pulled: positive past the far end,
  /// negative past the start.
  late final AnimationController _stretch = AnimationController(
    vsync: this,
    lowerBound: -SoftStretchIndicator.maxStretch,
    upperBound: SoftStretchIndicator.maxStretch,
    value: 0,
  );

  /// The current drag past the end, as a share of the list's size.
  double _pulled = 0;

  /// Null until the current scroll first passes an end.
  bool? _accepted;

  @override
  void dispose() {
    _stretch.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    // Only this list, not one nested inside it.
    if (notification.depth != 0) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      _pulled = 0;
      _accepted = null;
    } else if (notification is OverscrollNotification) {
      _onOverscroll(notification);
    } else if (notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      _release();
    }
    return false;
  }

  void _onOverscroll(OverscrollNotification notification) {
    if (_accepted == null) {
      // Lets widgets such as RefreshIndicator switch the effect off.
      final OverscrollIndicatorNotification request =
          OverscrollIndicatorNotification(leading: notification.overscroll < 0);
      request.dispatch(context);
      // Flutter's own indicators read this the same way; there is no public
      // getter for it.
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      _accepted = request.accepted;
    }
    if (_accepted == false) {
      return;
    }
    if (notification.dragDetails != null) {
      _pulled +=
          notification.overscroll / notification.metrics.viewportDimension;
      // Quick at first, then harder to pull, like the real thing.
      _stretch.value =
          _pulled.sign *
          SoftStretchIndicator.maxStretch *
          (1 - math.exp(-_pulled.abs() * 8));
    } else if (notification.velocity != 0) {
      // A fling that hits the end.
      _stretch.value =
          notification.velocity.sign *
          SoftStretchIndicator.maxStretch *
          math.min(1, notification.velocity.abs() / 3000);
    }
  }

  void _release() {
    _pulled = 0;
    if (_stretch.value != 0) {
      _stretch.animateTo(0, duration: _releaseTime, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool reversed =
        widget.axisDirection == AxisDirection.up ||
        widget.axisDirection == AxisDirection.left;

    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: AnimatedBuilder(
        animation: _stretch,
        child: widget.child,
        builder: (context, child) => ClipRect(
          clipBehavior: _stretch.value == 0 ? Clip.none : Clip.hardEdge,
          child: StretchEffect(
            stretchStrength: reversed ? _stretch.value : -_stretch.value,
            axis: axisDirectionToAxis(widget.axisDirection),
            child: child!,
          ),
        ),
      ),
    );
  }
}
