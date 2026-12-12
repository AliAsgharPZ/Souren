import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// GPU-backed Liquid Glass. Impeller applies real backdrop refraction; other
/// renderers retain a translucent blurred surface without throwing.
class LiquidGlass extends StatefulWidget {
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
  State<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends State<LiquidGlass> {
  static Future<ui.FragmentProgram?>? _cachedProgram;
  static Future<ui.FragmentProgram?> _loadProgram() {
    return _cachedProgram ??= ui.FragmentProgram.fromAsset(
      'shaders/liquid_glass.frag',
    ).then<ui.FragmentProgram?>((program) => program).catchError(
      (Object _) => null,
    );
  }

  late final Future<ui.FragmentProgram?> _programFuture;
  ui.FragmentShader? _shader;
  ui.UniformFloatSlot? _touchX;
  ui.UniformFloatSlot? _touchY;
  ui.UniformFloatSlot? _pressedUniform;
  ui.UniformFloatSlot? _radiusUniform;
  ui.UniformFloatSlot? _refractionUniform;
  Offset _touch = const Offset(0.5, 0.5);
  double _pressed = 0;

  @override
  void initState() {
    super.initState();
    _programFuture = _loadProgram();
    _programFuture.then((program) {
      if (!mounted || program == null) return;
      ui.FragmentShader? shader;
      try {
        shader = program.fragmentShader();
        _touchX = shader.getUniformFloat('u_touch', 0);
        _touchY = shader.getUniformFloat('u_touch', 1);
        _pressedUniform = shader.getUniformFloat('u_pressed');
        _radiusUniform = shader.getUniformFloat('u_radius');
        _refractionUniform = shader.getUniformFloat('u_refraction');
        _shader = shader;
      } catch (_) {
        shader?.dispose();
        _shader = null;
        _touchX = null;
        _touchY = null;
        _pressedUniform = null;
        _radiusUniform = null;
        _refractionUniform = null;
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  void _trackPointer(PointerEvent event, {double? pressed}) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final size = box.size;
    if (size.width <= 0 || size.height <= 0) return;
    final next = Offset(
      (event.localPosition.dx / size.width).clamp(0.0, 1.0),
      (event.localPosition.dy / size.height).clamp(0.0, 1.0),
    );
    if ((next - _touch).distance < 0.002 &&
        (pressed == null || pressed == _pressed)) {
      return;
    }
    setState(() {
      _touch = next;
      if (pressed != null) _pressed = pressed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    ui.ImageFilter glassFilter = ui.ImageFilter.blur(
      sigmaX: widget.fallbackSigma,
      sigmaY: widget.fallbackSigma,
    );
    final uniformsReady = _touchX != null &&
        _touchY != null &&
        _pressedUniform != null &&
        _radiusUniform != null &&
        _refractionUniform != null;
    if (ui.ImageFilter.isShaderFilterSupported && shader != null && uniformsReady) {
      try {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        _touchX!.set(_touch.dx);
        _touchY!.set(_touch.dy);
        _pressedUniform!.set(_pressed);
        _radiusUniform!.set(widget.radius * dpr);
        _refractionUniform!.set(widget.refraction * dpr);
        glassFilter = ui.ImageFilter.shader(shader);
      } catch (_) {
        // Shader filters are renderer/device dependent; retain the blur surface.
      }
    }

    final surface = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.19),
            widget.tint,
            Colors.white.withValues(alpha: 0.045),
          ],
          stops: const [0, 0.48, 1],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.24),
          width: 0.8,
        ),
        borderRadius: BorderRadius.circular(widget.radius),
      ),
      child: widget.child,
    );

    final filtered = ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: BackdropFilter(filter: glassFilter, child: surface),
    );

    return Listener(
      onPointerDown: (event) => _trackPointer(event, pressed: 1),
      onPointerMove: (event) => _trackPointer(event),
      onPointerHover: (event) => _trackPointer(event),
      onPointerUp: (event) => _trackPointer(event, pressed: 0),
      onPointerCancel: (event) => _trackPointer(event, pressed: 0),
      child: filtered,
    );
  }
}
