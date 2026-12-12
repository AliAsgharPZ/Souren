import 'package:material_ui/material_ui.dart';

import 'data/store.dart';

/// Keeps Ario's sheet-settle haptic without changing the legacy sheet frame.
class PopupSheetFrame extends StatefulWidget {
  final Widget child;

  const PopupSheetFrame({super.key, required this.child});

  @override
  State<PopupSheetFrame> createState() => _PopupSheetFrameState();
}

class _PopupSheetFrameState extends State<PopupSheetFrame> {
  Animation<double>? _routeAnimation;
  bool _settleHapticSent = false;

  void _routeAnimationStatusChanged(AnimationStatus _) => _onRouteAnimation();

  void _onRouteAnimation() {
    if (_settleHapticSent || _routeAnimation?.status != AnimationStatus.completed) {
      return;
    }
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
  Widget build(BuildContext context) => widget.child;
}
