import 'package:flutter/physics.dart';
import 'liquid_glass.dart';
import 'package:material_ui/material_ui.dart';

/// A scroll-linked compacting header. The title continuously scales, lifts,
/// and softens as content moves beneath it; it never switches visibility.
class ScrollCollapsingHeader extends StatefulWidget {
  final Widget header;
  final Widget body;
  final double headerHeight;
  final bool enabled;
  final bool safeArea;

  const ScrollCollapsingHeader({
    super.key,
    required this.header,
    required this.body,
    this.headerHeight = 56,
    this.enabled = true,
    this.safeArea = false,
  });

  @override
  State<ScrollCollapsingHeader> createState() => _ScrollCollapsingHeaderState();
}

class _ScrollCollapsingHeaderState extends State<ScrollCollapsingHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _collapseSpring =
      AnimationController.unbounded(vsync: this)
        ..addListener(() {
          if (mounted) setState(() => _collapse = _collapseSpring.value);
        });
  double _collapse = 0;

  @override
  void dispose() {
    _collapseSpring.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    if (!widget.enabled ||
        notification.depth != 0 ||
        notification is! ScrollUpdateNotification) {
      return false;
    }
    final pixels = notification.metrics.pixels;
    final next = (pixels / 84).clamp(0.0, 1.0).toDouble();
    if ((next - _collapseSpring.value).abs() > 0.001) {
      _collapseSpring.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 157.9, damping: 25.1),
          _collapseSpring.value,
          next,
          _collapseSpring.velocity,
        ),
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final progress = _collapse.clamp(0.0, 1.0).toDouble();
    final compactHeight = widget.headerHeight * 0.82;
    final content = Column(
      children: [
        ClipRect(
          child: SizedBox(
            height: widget.headerHeight +
                (compactHeight - widget.headerHeight) * progress,
            child: Align(
              alignment: Alignment.center,
              child: Transform.translate(
                offset: Offset(0, -7 * progress),
                child: Transform.scale(
                  scale: 1 - 0.18 * progress,
                  alignment: Alignment.center,
                  child: Opacity(
                    opacity: 1 - 0.18 * progress,
                    child: LiquidGlass(
                    radius: widget.headerHeight * 0.45,
                    refraction: 2.5,
                    child: widget.header,
                  ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: widget.body,
          ),
        ),
      ],
    );
    return widget.safeArea ? SafeArea(child: content) : content;
  }
}
