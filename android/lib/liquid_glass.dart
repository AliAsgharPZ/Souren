import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Legacy-compatible translucent material: a simple backdrop blur without a
/// runtime shader, refraction uniforms, or GPU-specific rendering path.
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
    this.fallbackSigma = 12,
    this.tint = const Color(0x22FFFFFF),
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: child,
    ),
  );
}
