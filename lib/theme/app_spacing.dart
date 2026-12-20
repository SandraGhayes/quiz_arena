import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// The gaps and widths used by every screen. They live in the theme, next
/// to the colours and text styles, so no screen needs its own magic numbers.
///
/// Read them with `context.spacing.lg`.
@immutable
class AppSpacing extends ThemeExtension<AppSpacing> {
  /// 4: between an icon and its label.
  final double xs;

  /// 8: between related items.
  final double sm;

  /// 12: between list items and buttons.
  final double md;

  /// 16: the normal page padding.
  final double lg;

  /// 24: between sections.
  final double xl;

  /// 32: around big headings and empty states.
  final double xxl;

  /// Corner radius of cards and buttons.
  final double radius;

  /// Widest a form (login, profile) is allowed to be.
  final double formWidth;

  /// Widest a list or a single column of content is allowed to be.
  final double contentWidth;

  /// Widest the game screens are allowed to be.
  final double gameWidth;

  const AppSpacing({
    this.xs = 4,
    this.sm = 8,
    this.md = 12,
    this.lg = 16,
    this.xl = 24,
    this.xxl = 32,
    this.radius = 12,
    this.formWidth = 420,
    this.contentWidth = 600,
    this.gameWidth = 800,
  });

  static const AppSpacing standard = AppSpacing();

  /// Padding of 16 on every side.
  EdgeInsets get page => EdgeInsets.all(lg);

  @override
  AppSpacing copyWith({
    double? xs,
    double? sm,
    double? md,
    double? lg,
    double? xl,
    double? xxl,
    double? radius,
    double? formWidth,
    double? contentWidth,
    double? gameWidth,
  }) {
    return AppSpacing(
      xs: xs ?? this.xs,
      sm: sm ?? this.sm,
      md: md ?? this.md,
      lg: lg ?? this.lg,
      xl: xl ?? this.xl,
      xxl: xxl ?? this.xxl,
      radius: radius ?? this.radius,
      formWidth: formWidth ?? this.formWidth,
      contentWidth: contentWidth ?? this.contentWidth,
      gameWidth: gameWidth ?? this.gameWidth,
    );
  }

  @override
  AppSpacing lerp(ThemeExtension<AppSpacing>? other, double t) {
    if (other is! AppSpacing) {
      return this;
    }
    double mix(double a, double b) => lerpDouble(a, b, t)!;
    return AppSpacing(
      xs: mix(xs, other.xs),
      sm: mix(sm, other.sm),
      md: mix(md, other.md),
      lg: mix(lg, other.lg),
      xl: mix(xl, other.xl),
      xxl: mix(xxl, other.xxl),
      radius: mix(radius, other.radius),
      formWidth: mix(formWidth, other.formWidth),
      contentWidth: mix(contentWidth, other.contentWidth),
      gameWidth: mix(gameWidth, other.gameWidth),
    );
  }
}

extension AppSpacingContext on BuildContext {
  /// The spacing of the current theme. A theme without the extension (some
  /// tests build a bare MaterialApp) gets the standard values.
  AppSpacing get spacing =>
      Theme.of(this).extension<AppSpacing>() ?? AppSpacing.standard;
}
