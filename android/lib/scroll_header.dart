import 'package:material_ui/material_ui.dart';

import 'legacy_souren.dart' as legacy;

/// Compatibility adapter for Ario pages, delegating to the v0.4.7.9 header.
class ScrollCollapsingHeader extends StatelessWidget {
  final Widget header;
  final Widget body;
  final double headerHeight;
  final bool enabled;
  final bool safeArea;

  const ScrollCollapsingHeader({
    super.key,
    required this.header,
    required this.body,
    this.headerHeight = 120,
    this.enabled = true,
    this.safeArea = false,
  });

  @override
  Widget build(BuildContext context) {
    final child = legacy.ScrollAwarePageShell(
      header: header,
      body: body,
      headerHeight: headerHeight,
      autoHide: enabled,
    );
    return safeArea ? SafeArea(child: child) : child;
  }
}
