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

class _ScrollCollapsingHeaderState extends State<ScrollCollapsingHeader> {
  double _collapse = 0;

  bool _onScroll(ScrollNotification notification) {
    if (!widget.enabled ||
        notification.depth != 0 ||
        notification is! ScrollUpdateNotification) {
      return false;
    }
    final pixels = notification.metrics.pixels;
    final next = (pixels / 84).clamp(0.0, 1.0).toDouble();
    if ((next - _collapse).abs() > 0.001) {
      setState(() => _collapse = next);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final progress = _collapse;
    final compactHeight = widget.headerHeight * 0.86;
    final content = Column(
      children: [
        ClipRect(
          child: SizedBox(
            height: widget.headerHeight +
                (compactHeight - widget.headerHeight) * progress,
            child: Align(
              alignment: Alignment.center,
              child: Transform.translate(
                offset: Offset(0, -5 * progress),
                child: Transform.scale(
                  scale: 1 - 0.12 * progress,
                  alignment: Alignment.center,
                  child: Opacity(
                    opacity: 1 - 0.10 * progress,
                    child: widget.header,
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
