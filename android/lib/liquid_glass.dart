import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Legacy v0.4.7.9 glass surface: a simple 10px backdrop blur with a
/// translucent, softly bordered tint. It deliberately avoids runtime shader
/// compilation, pointer uniforms, and renderer-specific shader filters.
class LiquidGlass extends StatelessWidget {
  final Widget child;
  final double radius;
  final double refraction;
  final double fallbackSigma;
  final Color tint;

  const LiquidGlass({
    super.key,
    required this.child,
    this.radius = 28,
    this.refraction = 2.8,
    this.fallbackSigma = 10,
    this.tint = const Color(0x22FFFFFF),
  });

  @override
  Widget build(BuildContext context) {
    final fill = tint.withValues(alpha: tint.a < 0.3 ? 0.55 : tint.a);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: fallbackSigma,
          sigmaY: fallbackSigma,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: tint.withValues(alpha: 0.72),
              width: 0.8,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
