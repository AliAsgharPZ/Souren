import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'data/store.dart';

const MethodChannel _deviceShapeChannel = MethodChannel('souren/device');

Future<double> _readBottomDisplayCornerRadius() async {
  try {
    final radius = await _deviceShapeChannel
        .invokeMethod<double>('bottomDisplayCornerRadiusDp');
    if (radius != null && radius.isFinite && radius > 0) return radius;
  } catch (_) {
    // Older Android versions and platforms without a public API use fallback.
  }
  return 28;
}

/// Gives every popup the same 16dp screen inset and follows the physical
/// display's lower corner curve when Android exposes its rounded-corner data.
class PopupSheetFrame extends StatefulWidget {
  final Widget child;

  const PopupSheetFrame({super.key, required this.child});

  @override
  State<PopupSheetFrame> createState() => _PopupSheetFrameState();
}

class _PopupSheetFrameState extends State<PopupSheetFrame> {
  late final Future<double> _cornerRadius = _readBottomDisplayCornerRadius();
  Animation<double>? _routeAnimation;
  bool _settleHapticSent = false;

  void _routeAnimationStatusChanged(AnimationStatus _) => _onRouteAnimation();

  void _onRouteAnimation() {
    if (_settleHapticSent || _routeAnimation?.status != AnimationStatus.completed) return;
    _settleHapticSent = true;
    AppHaptics.sheetSettle();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextAnimation = ModalRoute.of(context)?.animation;
    if (identical(nextAnimation, _routeAnimation)) return;
    _routeAnimation?.removeStatusListener(_routeAnimationStatusChanged);
    _routeAnimation = nextAnimation;
    _routeAnimation?.addStatusListener(_routeAnimationStatusChanged);
    _onRouteAnimation();
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_routeAnimationStatusChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<double>(
      future: _cornerRadius,
      builder: (context, snapshot) {
        final displayRadius = snapshot.data ?? 28;
        // The popup is inset by 16dp on both axes, so reduce the display
        // radius by that same inset to keep both arcs concentric.
        final bottomRadius = (displayRadius - 16).clamp(0.0, 56.0).toDouble();
        const topRadius = 56 * 0.45;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(topRadius),
              topRight: Radius.circular(topRadius),
            ).copyWith(
              bottomLeft: Radius.circular(bottomRadius),
              bottomRight: Radius.circular(bottomRadius),
            ),
            child: Material(
              color: Colors.transparent,
              child: widget.child,
            ),
          ),
        );
      },
    );
  }
}
