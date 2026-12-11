import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_drawing/path_drawing.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'lucide.dart';
import 'share.dart';
import 'scroll_header.dart';
import 'liquid_glass.dart';
import 'popup_sheet.dart';
import 'answer_celebration.dart';

import 'data/store.dart';
import 'data/ario_curriculum.dart';
import 'data/ario_gamification.dart';
import 'data/ario_lab.dart';
import 'ario_writing.dart';
import 'ario_lab.dart';
import 'data/ganjoor_pack.dart';
import 'data/ganjoor_metadata.dart';
import 'data/persian_roots.dart';
import 'data/widget_snapshot.dart';
import 'engine/corrector.dart';

/// App palette — pal.bg light theme, warm dark theme. `pal` is set from
/// the user's settings before every build of the app chrome.
class Pal {
  final Color bg, cardC, pillC, ink, muted, sel, div, faint, accent;
  const Pal(
    this.bg,
    this.cardC,
    this.pillC,
    this.ink,
    this.muted,
    this.sel,
    this.div,
    this.faint,
    this.accent,
  );
  static const light = Pal(
    Color(0xFFF7F1E3),
    Color(0xFFEFE7D4),
    Color(0xFFEEE6D2),
    Color(0xFF2B2620),
    Color(0xFF8A8172),
    Color(0xFF6E6455),
    Color(0xFFE2D8C2),
    Color(0xFFB4A888),
    Color(0xFFB3543F),
  );
  static const dark = Pal(
    Color(0xFF221E19),
    Color(0xFF2D2822),
    Color(0xFF342F28),
    Color(0xFFF0E7D3),
    Color(0xFFA79C86),
    Color(0xFF8A7B63),
    Color(0xFF403A31),
    Color(0xFF6E6455),
    Color(0xFFD08A6D),
  );
}

Pal pal = Pal.light;

/// Shared spring tokens for continuous, interruptible motion. Interactive
/// controls preserve current position and velocity when their target changes.
class Motion {
  static const fast = Duration(milliseconds: 220);
  static const base = Duration(milliseconds: 420);
  static const slow = Duration(milliseconds: 560);
  static const curve = _SpringCurve(SpringDescription(mass: 1, stiffness: 157.9, damping: 25.1), 0.56);
  static const snappy = _SpringCurve(SpringDescription(mass: 1, stiffness: 157.9, damping: 21.4), 0.52);
  static const bouncy = _SpringCurve(SpringDescription(mass: 1, stiffness: 157.9, damping: 17.6), 0.62);
  static const interactive = _SpringCurve(SpringDescription(mass: 1, stiffness: 1755, damping: 72), 0.24);
  static const staggerStep = Duration(milliseconds: 22);
  static const pressDown = Duration(milliseconds: 100);
  static const pressUp = Duration(milliseconds: 300);
  static const spring = bouncy;
}

class _SpringCurve extends Curve {
  final SpringDescription description;
  final double durationSeconds;
  const _SpringCurve(this.description, this.durationSeconds);
  @override
  double transformInternal(double t) => SpringSimulation(description, 0, 1, 0).x(t * durationSeconds);
}

class SpringPageTransitionsBuilder extends PageTransitionsBuilder {
  const SpringPageTransitionsBuilder();
  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final incoming = CurvedAnimation(parent: animation, curve: Motion.curve);
    final outgoing = CurvedAnimation(parent: secondaryAnimation, curve: Motion.snappy);
    return SlideTransition(
      position: Tween<Offset>(begin: const Offset(0.085, 0), end: Offset.zero).animate(incoming),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.965, end: 1).animate(incoming),
        child: SlideTransition(
          position: Tween<Offset>(begin: Offset.zero, end: const Offset(-0.035, 0)).animate(outgoing),
          child: ScaleTransition(
            scale: Tween<double>(begin: 1, end: 0.985).animate(outgoing),
            child: child,
          ),
        ),
      ),
    );
  }
}

Future<T?> showSpringBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: barrierDismissible,
    enableDrag: barrierDismissible,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.34),
    sheetAnimationStyle: const AnimationStyle(
      curve: Motion.bouncy,
      reverseCurve: Motion.snappy,
      duration: Motion.slow,
      reverseDuration: Motion.base,
    ),
    builder: (sheetContext) => PopupSheetFrame(child: (LiquidGlass(
      radius: capR(56),
      refraction: 2.6,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.92,
        ),
        child: builder(sheetContext),
      ),
    ))),
  );
}

PageRoute<T> _softRoute<T>(Widget page) =>
    MaterialPageRoute<T>(builder: (_) => page);

/// Radius at 90% of the maximum possible roundness for a supplied
/// diameter (half the diameter is the maximum radius).
double capR(double maximumDiameter) => maximumDiameter * 0.45;

/// Clips a card to exactly 90% of its maximum possible corner roundness.
class _NinetyPercentRoundClipper extends CustomClipper<Path> {
  const _NinetyPercentRoundClipper();

  @override
  Path getClip(Size size) {
    final radius = size.shortestSide * 0.45;
    return Path()
      ..addRRect(RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(radius),
      ));
  }

  @override
  bool shouldReclip(covariant _NinetyPercentRoundClipper oldClipper) => false;
}

/// Return a deterministic daily word, or null when no translated entries exist.
Entry? dailyWordFor(Iterable<Entry> entries, DateTime date) {
  final available = entries.where((entry) => entry.hasFa).toList(growable: false);
  if (available.isEmpty) return null;
  final index = (date.year * 372 + date.month * 31 + date.day) % available.length;
  return available[index];
}

/// Advance a saved-content filter using physical swipe velocity in RTL layout.
/// A leftward swipe moves forward; a rightward swipe moves backward.
int nextRtlSwipeFilterIndex(
  int current,
  double velocity,
  int itemCount, {
  double minimumVelocity = 180,
}) {
  if (itemCount <= 0 || !velocity.isFinite || velocity.abs() < minimumVelocity) {
    return current;
  }
  final index = ((current % itemCount) + itemCount) % itemCount;
  final delta = velocity < 0 ? 1 : -1;
  return (index + delta + itemCount) % itemCount;
}

class _SwipePageTransition extends StatelessWidget {
  final Animation<double> animation;
  final ValueNotifier<int> direction;
  final Widget child;

  const _SwipePageTransition({
    required this.animation,
    required this.direction,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([animation, direction]),
    child: child,
    builder: (context, child) {
      final progress = Motion.curve.transform(animation.value).clamp(0.0, 1.0).toDouble();
      final exiting = animation.status == AnimationStatus.reverse;
      final sign = direction.value * (exiting ? -1 : 1);
      return Transform.translate(
        offset: Offset(sign * 0.10 * (1 - progress) * MediaQuery.sizeOf(context).width, 0),
        child: Transform.scale(scale: 0.975 + (0.025 * progress), child: child),
      );
    },
  );
}

/// Bottom clearance for tab-page scrollables: the floating nav bar is
/// ~83px tall with a 14px bottom margin, so the last list item must end
/// ~116px above the viewport floor to never hide behind the bar.
const double kNavClearance = 116;

/// Shared spring-and-travel transition for tab and local content changes.
Widget enterTransition(Widget child, Animation<double> animation) {
  final curved = CurvedAnimation(parent: animation, curve: Motion.curve);
  return SlideTransition(
    position: Tween<Offset>(begin: const Offset(0, 0.045), end: Offset.zero).animate(curved),
    child: ScaleTransition(
      scale: Tween<double>(begin: 0.975, end: 1).animate(curved),
      child: child,
    ),
  );
}

/// A double that animates smoothly from its previous value (profile
/// progress bar, score count-up) instead of jumping on every rebuild.
class AnimatedValue extends StatefulWidget {
  final double value;
  final Widget Function(double value) builder;
  const AnimatedValue({super.key, required this.value, required this.builder});
  @override
  State<AnimatedValue> createState() => _AnimatedValueState();
}

class _AnimatedValueState extends State<AnimatedValue>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _reduceMotion = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController.unbounded(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!_initialized) {
      _initialized = true;
      if (_reduceMotion) {
        _ctrl.value = widget.value;
      } else if (widget.value != 0) {
        _animateTo(widget.value);
      }
    } else if (_reduceMotion) {
      _ctrl.stop();
      _ctrl.value = widget.value;
    }
  }

  void _animateTo(double target) {
    if (_reduceMotion) {
      _ctrl.value = target;
      return;
    }
    _ctrl.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 157.9, damping: 17.6),
        _ctrl.value,
        target,
        _ctrl.velocity,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedValue old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _animateTo(widget.value);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => widget.builder(_ctrl.value),
    );
  }
}

/// Scroll-edge masks: fully opaque at the edge, fading to transparent.
/// The top mask is absent at scroll position zero and eases in as content moves.
class ScrollFade extends StatefulWidget {
  final Widget child;
  final bool alwaysVisible;
  final double fadeExtent;
  final double bottomFadeExtent;
  final double fadeStrength;

  const ScrollFade({
    super.key,
    required this.child,
    this.alwaysVisible = false,
    this.fadeExtent = 0.12,
    this.bottomFadeExtent = 0.12,
    this.fadeStrength = 1.0,
  });

  @override
  State<ScrollFade> createState() => _ScrollFadeState();
}

class _ScrollFadeState extends State<ScrollFade> {
  double _top = 0;
  double _bottom = 0;

  double _smooth(double value) {
    final p = value.clamp(0.0, 1.0);
    return p * p * (3 - 2 * p);
  }

  void _update(ScrollMetrics metrics) {
    const topTransition = 120.0;
    const bottomTransition = 88.0;
    final top = widget.alwaysVisible
        ? 1.0
        : _smooth(metrics.pixels / topTransition);
    final bottom = metrics.maxScrollExtent <= 0
        ? 0.0
        : _smooth(metrics.extentAfter / bottomTransition);
    if ((top - _top).abs() > 0.003 || (bottom - _bottom).abs() > 0.003) {
      setState(() {
        _top = top;
        _bottom = bottom;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final extent = widget.fadeExtent.clamp(0.06, 0.30);
    final bottomExtent = widget.bottomFadeExtent.clamp(0.06, 0.30);
    final strength = widget.fadeStrength.clamp(0.0, 1.0);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) {
        _update(n.metrics);
        return false;
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n is ScrollUpdateNotification ||
              n is OverscrollNotification ||
              n is ScrollEndNotification) {
            _update(n.metrics);
          }
          return false;
        },
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) {
            final top = _top * strength;
            final bottom = _bottom * strength;
            final topEnd = extent;
            final bottomStart = 1 - bottomExtent;
            final colors = <Color>[
              Color.fromRGBO(0, 0, 0, 1 - top),
              Color.fromRGBO(0, 0, 0, 1 - top * 0.82),
              Color.fromRGBO(0, 0, 0, 1 - top * 0.48),
              Colors.black,
              Colors.black,
              Color.fromRGBO(0, 0, 0, 1 - bottom * 0.48),
              Color.fromRGBO(0, 0, 0, 1 - bottom * 0.82),
              Color.fromRGBO(0, 0, 0, 1 - bottom),
            ];
            final stops = <double>[
              0,
              topEnd * 0.22,
              topEnd * 0.52,
              topEnd,
              bottomStart,
              bottomStart + bottomExtent * 0.48,
              bottomStart + bottomExtent * 0.78,
              1,
            ];
            return LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors,
              stops: stops,
            ).createShader(rect);
          },
          child: widget.child,
        ),
      ),
    );
  }
}

/// Horizontal progression through every Souren level. The current level is
/// brought into view on entry; edge masks hint that more levels continue both ways.
class _LevelProgressionStrip extends StatefulWidget {
  final List<(int, String)> levels;
  final int currentIndex;

  const _LevelProgressionStrip({
    required this.levels,
    required this.currentIndex,
  });

  @override
  State<_LevelProgressionStrip> createState() => _LevelProgressionStripState();
}

class _LevelProgressionStripState extends State<_LevelProgressionStrip> {
  final ScrollController _controller = ScrollController();
  final GlobalKey _currentCardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final currentContext = _currentCardKey.currentContext;
      if (!mounted || currentContext == null) return;
      Scrollable.ensureVisible(
        currentContext,
        alignment: .5,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutBack,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 100,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0x22FFFFFF),
            Color(0xFFFFFFFF),
            Color(0xFFFFFFFF),
            Color(0x22FFFFFF),
          ],
          stops: [0, .13, .87, 1],
        ).createShader(rect),
        child: SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < widget.levels.length; index++)
                Padding(
                  padding: EdgeInsets.only(left: index == 0 ? 0 : 9),
                  child: Builder(builder: (context) {
                    final level = widget.levels[index];
                    final active = index == widget.currentIndex;
                    return Container(
                      key: active ? _currentCardKey : null,
                      width: 132,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: active ? pal.pillC : pal.cardC,
                        borderRadius: BorderRadius.circular(capR(82)),
                        border: Border.all(
                          color: active ? pal.accent : pal.div.withValues(alpha: .7),
                          width: active ? 1.6 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            active ? 'سطح فعلی' : 'سطح ${faNum(index + 1)}',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: active ? pal.accent : pal.muted,
                              fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            level.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: pal.ink,
                              fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${faNum(level.$1)} امتیاز',
                            style: TextStyle(fontSize: 9.5, color: pal.faint),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compatibility wrapper for the shared continuous collapsing header.
class ScrollAwarePageShell extends StatelessWidget {
  final Widget header;
  final Widget body;
  final double headerHeight;
  final bool autoHide;

  const ScrollAwarePageShell({
    super.key,
    required this.header,
    required this.body,
    this.headerHeight = 56,
    this.autoHide = true,
  });

  @override
  Widget build(BuildContext context) => ScrollCollapsingHeader(
    header: header,
    body: body,
    headerHeight: headerHeight,
    enabled: autoHide,
  );
}

/// Shared edge treatment for scrollable lists in both Souren and Ario.
Widget edgeFade({
  required Widget child,
  bool alwaysVisible = false,
  double fadeExtent = 0.12,
  double bottomFadeExtent = 0.12,
  double fadeStrength = 1.0,
}) => ScrollFade(
  alwaysVisible: alwaysVisible,
  fadeExtent: fadeExtent,
  bottomFadeExtent: bottomFadeExtent,
  fadeStrength: fadeStrength,
  child: child,
);

/// Apple-like press feedback for every custom button: the control
/// dips subtly (scale 0.975 + slight dim) the moment the finger lands and
/// springs back on release. Material buttons already do their own
/// splash; this is for the GestureDetector-based controls that had
/// no reaction at all when held.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.975,
  });
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _scaleController = AnimationController(
    vsync: this,
    lowerBound: .92,
    upperBound: 1.02,
    value: 1,
  );

  void _set(bool value) {
    if (_pressed == value) return;
    if (value) AppHaptics.press();
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    setState(() => _pressed = value);
    if (reduceMotion) {
      _scaleController.value = 1;
      return;
    }
    final target = value ? widget.scale.clamp(.92, 1.02).toDouble() : 1.0;
    _scaleController.animateWith(
      SpringSimulation(
        const SpringDescription(
          mass: 1,
          stiffness: 1755,
          damping: 72,
        ),
        _scaleController.value,
        target,
        _scaleController.velocity,
      ),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onLongPressEnd: (_) => _set(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress ?? widget.onTap,
      child: AnimatedBuilder(
        animation: _scaleController,
        child: widget.child,
        builder: (context, child) => Transform.scale(
          scale: reduceMotion ? 1.0 : _scaleController.value,
          child: child,
        ),
      ),
    );
  }
}

/// One pressable outline icon: never filled. Inactive = one faded
/// color; active = [activeColor] (red for like, black for bookmark).
Widget pressIcon({
  required bool active,
  required IconData icon,
  required Color activeColor,
  required VoidCallback onTap,
}) {
  final inactive = pal.muted.withValues(alpha: 0.55);
  return Pressable(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Icon(
        icon,
        size: 21,
        color: active ? activeColor : inactive,
        fill: active ? 1 : 0,
        weight: active ? 600 : 400,
      ),
    ),
  );
}

/// Like + bookmark actions, side by side everywhere: outline icons only.
/// Personal state is stored per account; no global like totals are requested
/// or rendered.
class LikeBookmarkButtons extends StatelessWidget {
  final bool liked;
  final bool bookmarked;
  final VoidCallback onToggleLike;
  final VoidCallback onToggleBookmark;
  const LikeBookmarkButtons({
    super.key,
    required this.liked,
    required this.bookmarked,
    required this.onToggleLike,
    required this.onToggleBookmark,
  });

  @override
  Widget build(BuildContext context) {
    void runToggle({
      required bool wasActive,
      required String message,
      required VoidCallback action,
    }) {
      action();
      if (!wasActive) return;
      showTopBanner(
        context,
        title: 'تغییر پسند',
        message: message,
        duration: const Duration(seconds: 10),
        actionLabel: 'واگردانی',
        onAction: action,
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        pressIcon(
          active: liked,
          icon: Symbols.favorite_rounded,
          activeColor: pal.accent,
          onTap: () => runToggle(
            wasActive: liked,
            message: 'از پسندیده‌ها حذف شد',
            action: onToggleLike,
          ),
        ),
        pressIcon(
          active: bookmarked,
          icon: Symbols.bookmark_rounded,
          activeColor: pal.ink,
          onTap: () => runToggle(
            wasActive: bookmarked,
            message: 'از نشان‌شده‌ها حذف شد',
            action: onToggleBookmark,
          ),
        ),
      ],
    );
  }
}

/// A short description slides down from the top of the screen like a
/// notification, then slides back up. Used for badge descriptions.
void showTopBanner(
  BuildContext context, {
  required String title,
  required String message,
  Duration duration = const Duration(seconds: 3),
  String? actionLabel,
  VoidCallback? onAction,
  int rewardPoints = 0,
  int rewardCoins = 0,
}) {
  final overlay = Overlay.of(context);
  var gone = false;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _TopBanner(
      title: title,
      message: message,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
      rewardPoints: rewardPoints,
      rewardCoins: rewardCoins,
      onDone: () {
        if (!gone) {
          gone = true;
          entry.remove();
        }
      },
    ),
  );
  overlay.insert(entry);
}

class _TopBanner extends StatefulWidget {
  final String title;
  final String message;
  final Duration duration;
  final String? actionLabel;
  final VoidCallback? onAction;
  final int rewardPoints, rewardCoins;
  final VoidCallback onDone;
  const _TopBanner({
    required this.title,
    required this.message,
    required this.duration,
    required this.actionLabel,
    required this.onAction,
    required this.rewardPoints,
    required this.rewardCoins,
    required this.onDone,
  });
  @override
  State<_TopBanner> createState() => _TopBannerState();
}

class _TopBannerState extends State<_TopBanner> {
  bool _visible = false;
  bool _dismissScheduled = false;

  void _dismiss() {
    if (_dismissScheduled) return;
    _dismissScheduled = true;
    if (mounted) setState(() => _visible = false);
    Future.delayed(Motion.base, widget.onDone);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
    Future.delayed(widget.duration, _dismiss);
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 16,
      right: 16,
      child: SafeArea(
        bottom: false,
        minimum: const EdgeInsets.only(top: 8),
        child: AnimatedSlide(
          offset: _visible ? Offset.zero : const Offset(0, -1.2),
          duration: Motion.base,
          curve: Motion.spring,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _dismiss,
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) < -120) _dismiss();
            },
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: pal.cardC,
                  borderRadius: BorderRadius.circular(capR(52)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.07),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.badgeCheck, size: 20, color: pal.sel),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(widget.title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: pal.ink)),
                          const SizedBox(height: 2),
                          Text(widget.message, style: TextStyle(fontSize: 12.5, color: pal.muted, height: 1.5)),
                          if (widget.rewardPoints > 0 || widget.rewardCoins > 0) ...[
                            const SizedBox(height: 9),
                            AnimatedSlide(
                              offset: _visible ? Offset.zero : const Offset(0, .8),
                              duration: Motion.base,
                              curve: Motion.bouncy,
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                if (widget.rewardPoints > 0) AnswerRewardChip(
                                  label: '+${faNum(widget.rewardPoints)}',
                                  icon: Icons.stars_rounded,
                                  color: pal.sel,
                                  foreground: pal.bg,
                                ),
                                if (widget.rewardPoints > 0 && widget.rewardCoins > 0)
                                  const SizedBox(width: 7),
                                if (widget.rewardCoins > 0) AnswerRewardChip(
                                  label: '+${faNum(widget.rewardCoins)}',
                                  icon: Icons.monetization_on_rounded,
                                  color: pal.accent,
                                  foreground: pal.bg,
                                ),
                              ]),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (widget.actionLabel != null && widget.onAction != null) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () {
                          widget.onAction!();
                          _dismiss();
                        },
                        child: Text(widget.actionLabel!),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The meaning text for a row: all meanings joined, or just the
/// first one when [single] (home rows show one meaning, one line).
String meaningText(Entry e, {bool single = false}) {
  if (!e.hasFa) return 'برابر فارسی ثبت نشده';
  return single ? e.fa.first : e.fa.join('، ');
}

/// The ONE detail card for words and proverbs alike (round 3): same
/// size, shape and options — like, bookmark, share, copy. The sheet
/// keeps its own visual state and updates in place, so toggling like
/// or bookmark never closes it and never opens another card.
class DetailSheet extends StatefulWidget {
  final ShareCardData card;
  final bool initialLiked;
  final bool initialBookmarked;
  final Future<void> Function() onToggleLike;
  final Future<void> Function() onToggleBookmark;
  final VoidCallback? onOpenEtymology;
  final String? etymologyWord;
  final List<String> relatedPersianWords;
  final String? relatedPoemTitle;
  final List<Entry> relatedEntries;
  final void Function(Entry)? onOpenRelatedEntry;
  final List<String> copyableLines;
  final bool showActions;
  const DetailSheet({
    super.key,
    required this.card,
    required this.initialLiked,
    required this.initialBookmarked,
    required this.onToggleLike,
    required this.onToggleBookmark,
    this.onOpenEtymology,
    this.etymologyWord,
    this.relatedPersianWords = const [],
    this.relatedPoemTitle,
    this.relatedEntries = const [],
    this.onOpenRelatedEntry,
    this.copyableLines = const [],
    this.showActions = true,
  });
  @override
  State<DetailSheet> createState() => _DetailSheetState();
}

class _DetailSheetState extends State<DetailSheet> {
  late bool _liked = widget.initialLiked;
  late bool _bookmarked = widget.initialBookmarked;

  Future<void> _copyText(String value, String message) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    showTopBanner(context, title: 'انجام شد', message: message);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 12, 26, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: pal.muted.withValues(alpha: .35),
              borderRadius: BorderRadius.circular(capR(7)),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: widget.copyableLines.isEmpty
                    ? Text(
                        widget.card.title,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < widget.copyableLines.length; i++)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: SelectableText(
                                widget.copyableLines[i],
                                textAlign: TextAlign.right,
                                textDirection: TextDirection.rtl,
                                style: const TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w700,
                                  height: 1.7,
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
              if (widget.showActions)
                LikeBookmarkButtons(
                  liked: _liked,
                  bookmarked: _bookmarked,
                  onToggleLike: () async {
                    setState(() => _liked = !_liked);
                    await widget.onToggleLike();
                  },
                  onToggleBookmark: () async {
                    setState(() => _bookmarked = !_bookmarked);
                    await widget.onToggleBookmark();
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (widget.card.breadcrumb != null) ...[
            const SizedBox(height: 5),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                widget.card.breadcrumb!,
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                style: TextStyle(color: pal.faint, fontSize: 11.5, height: 1.6),
              ),
            ),
          ],
          if (widget.card.meaning != null) ...[
            const SizedBox(height: 9),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                widget.card.meaning!,
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                style: TextStyle(color: pal.muted, fontSize: 14, height: 1.8),
              ),
            ),
          ],
          if (widget.card.lines.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                widget.card.lines.join('\n'),
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                style: TextStyle(color: pal.muted, fontSize: 14, height: 1.8),
              ),
            ),
          if (widget.copyableLines.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'برای کپی بیت از دکمهٔ کپی و برای واژه یا مصراع، متن را انتخاب کنید.',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: pal.faint, fontSize: 10.5),
                ),
              ),
            ),
          if (widget.card.caption != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                widget.card.caption!,
                style: TextStyle(color: pal.faint, fontSize: 12.5),
              ),
            ),
          ],
          if (widget.relatedEntries.isNotEmpty) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'واژه‌های موجود در این بیت',
                style: TextStyle(
                  color: pal.muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in widget.relatedEntries)
                  GestureDetector(
                    onLongPress: () => _copyText(entry.ar, 'واژه کپی شد'),
                    child: ActionChip(
                      label: Text(entry.ar),
                      onPressed: widget.onOpenRelatedEntry == null
                          ? null
                          : () => widget.onOpenRelatedEntry!(entry),
                      backgroundColor: pal.pillC,
                      side: BorderSide(color: pal.div),
                      labelStyle: TextStyle(
                        color: pal.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Pressable(
                  onTap: () {
                    showModalBottomSheet<void>(
                      context: context,
                      sheetAnimationStyle: const AnimationStyle(
        curve: Motion.bouncy,
        reverseCurve: Motion.snappy,
        duration: Motion.slow,
        reverseDuration: Motion.base,
      ),
      isScrollControlled: true,
                      useSafeArea: true,
                      backgroundColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(capR(58)),
                        ),
                      ),
                      builder: (_) => PopupSheetFrame(child: (LiquidGlass(radius: capR(52), child: _ShareSheet(card: widget.card)))),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: pal.sel,
                      borderRadius: BorderRadius.circular(capR(48)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.share2, size: 18, color: pal.bg),
                        const SizedBox(width: 8),
                        Text(
                          'اشتراک‌گذاری',
                          style: TextStyle(
                            color: pal.bg,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Pressable(
                onTap: () async {
                  final copyText = widget.copyableLines.isEmpty
                      ? buildShareText(widget.card)
                      : widget.copyableLines.join('\n');
                  await Clipboard.setData(ClipboardData(text: copyText));
                  if (context.mounted) {
                    showTopBanner(
                      context,
                      title: 'کپی شد',
                      message: widget.copyableLines.isEmpty ? 'متن کپی شد' : 'بیت کپی شد',
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 18,
                  ),
                  decoration: BoxDecoration(
                    color: pal.pillC,
                    borderRadius: BorderRadius.circular(capR(48)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.copy, size: 18, color: pal.ink),
                      const SizedBox(width: 8),
                      Text(
                        'کپی',
                        style: TextStyle(color: pal.ink, fontSize: 14.5),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (widget.etymologyWord != null)
            _RootInfoCard(word: widget.etymologyWord!),
          if (widget.relatedPersianWords.isNotEmpty)
            _PoemUsageCard(
              words: widget.relatedPersianWords,
              title: widget.relatedPoemTitle ?? 'شعرهایی که این واژه در آن‌ها آمده',
            ),
          if (widget.onOpenEtymology != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: pal.ink,
                  side: BorderSide(color: pal.div),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(capR(48)),
                  ),
                ),
                onPressed: widget.onOpenEtymology,
                icon: Icon(LucideIcons.gitBranch, size: 18, color: pal.sel),
                label: const Text('دیدن ریشه‌شناسی واژه'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The shareable image for a word or proverb: everything we know
/// about it, laid out as a card. Rendered inside a RepaintBoundary
/// and captured to PNG for sharing/saving.
class ShareCardImage extends StatelessWidget {
  final ShareCardData card;
  const ShareCardImage({super.key, required this.card});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
      decoration: BoxDecoration(
        color: pal.bg,
        borderRadius: BorderRadius.zero,
        border: Border.all(color: pal.div),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (card.isProfile) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: pal.cardC,
                borderRadius: BorderRadius.circular(capR(52)),
                border: Border.all(color: pal.div),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: card.profileAvatarColor ?? pal.pillC,
                          borderRadius: BorderRadius.circular(capR(46)),
                        ),
                        child: Icon(
                          card.profileAvatarIcon ?? LucideIcons.user,
                          color: pal.ink,
                          size: 24,
                        ),
                      ),
                      const Spacer(),
                      Icon(LucideIcons.sparkles, color: pal.accent, size: 19),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    card.title,
                    style: TextStyle(
                      color: pal.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    card.profileLevel ?? 'سطح آغازین',
                    style: TextStyle(color: pal.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Icon(LucideIcons.award, color: pal.accent, size: 19),
                      const SizedBox(width: 8),
                      Text(
                        faNum(card.profileScore ?? 0),
                        style: TextStyle(
                          color: pal.ink,
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          'امتیاز',
                          style: TextStyle(color: pal.muted, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ] else
            Text(
              card.title,
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: pal.ink,
              height: 1.75,
            ),
          ),
          const SizedBox(height: 10),
          if (card.breadcrumb != null) ...[
            const SizedBox(height: 4),
            Text(
              card.breadcrumb!,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontSize: 12, color: pal.faint, height: 1.6),
            ),
          ],
          if (card.meaning != null) ...[
            const SizedBox(height: 8),
            Text(
              card.meaning!,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontSize: 15, color: pal.muted, height: 1.8),
            ),
          ],
          for (final line in card.lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                line,
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontSize: 15, color: pal.muted, height: 1.8),
              ),
            ),
          if (card.caption != null) ...[
            const SizedBox(height: 8),
            Text(
              card.caption!,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontSize: 12.5, color: pal.faint),
            ),
          ],
          const SizedBox(height: 14),
          Divider(height: 1, color: pal.div),
          const SizedBox(height: 10),
          Row(
            textDirection: TextDirection.rtl,
            children: [
              const SourenLogo(width: 34, animate: false),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '، واژه‌نامه عربی به فارسی',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontSize: 12, color: pal.muted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Share sheet: pick a format (text / image / text + image) and what
/// to do with it (share / save to phone / copy). The image format
/// shows a live preview of the card that will be shared.
class _ShareSheet extends StatefulWidget {
  final ShareCardData card;
  const _ShareSheet({required this.card});
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  ShareFormat _format = ShareFormat.image;
  final _cardKey = GlobalKey();
  bool _busy = false;

  Future<Uint8List?> _capturePng() async {
    final boundary =
        _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || !boundary.attached || !boundary.hasSize) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  String _doneMessage(ShareAction action) => switch (action) {
    ShareAction.share => 'فرستاده شد',
    ShareAction.save => 'در گوشی ذخیره شد',
    ShareAction.copy => _format == ShareFormat.image
        ? 'در گوشی ذخیره شد'
        : 'کپی شد',
  };

  Future<void> _run(ShareAction action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final text = buildShareText(widget.card);
      Uint8List? png;
      if (_format != ShareFormat.text) {
        // The scrollable preview is laid out before capture.
        await WidgetsBinding.instance.endOfFrame;
        png = await _capturePng();
      }
      final name = 'souren-${DateTime.now().millisecondsSinceEpoch}.png';
      var ok = false;
      switch ((_format, action)) {
        case (ShareFormat.text, ShareAction.share):
          ok = await ShareService.shareText(text);
        case (ShareFormat.text, ShareAction.save):
          ok = await ShareService.saveText(
            text,
            name.replaceAll('.png', '.txt'),
          );
        case (ShareFormat.text, ShareAction.copy):
          await Clipboard.setData(ClipboardData(text: text));
          ok = true;
        case (ShareFormat.image, ShareAction.share):
          ok = png != null && await ShareService.shareImage(png, name);
        case (ShareFormat.image, ShareAction.save):
          ok = png != null && await ShareService.saveImage(png, name);
        case (ShareFormat.image, ShareAction.copy):
          // The platform clipboard does not accept image data; save the PNG.
          ok = png != null && await ShareService.saveImage(png, name);
        case (ShareFormat.textAndImage, ShareAction.share):
          ok =
              png != null &&
              await ShareService.shareTextAndImage(text, png, name);
        case (ShareFormat.textAndImage, ShareAction.save):
          ok = png != null && await ShareService.saveImage(png, name);
        case (ShareFormat.textAndImage, ShareAction.copy):
          await Clipboard.setData(ClipboardData(text: text));
          ok = true;
      }
      if (!mounted) return;
      showTopBanner(
        context,
        title: ok ? 'انجام شد' : 'ناموفق',
        message: ok ? _doneMessage(action) : 'انجام نشد؛ دوباره تلاش کنید',
      );
      if (ok) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('انجام نشد؛ دوباره تلاش کنید')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxSheetHeight = MediaQuery.sizeOf(context).height * .9;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: Material(
        color: pal.bg,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(capR(56)),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(
            26,
            12,
            26,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: pal.div,
                  borderRadius: BorderRadius.circular(capR(4)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(LucideIcons.share2, color: pal.accent, size: 19),
                  const SizedBox(width: 9),
                  Text(
                    'کارت نمایه',
                    style: TextStyle(
                      color: pal.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'بستن',
                    visualDensity: VisualDensity.compact,
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    icon: Icon(LucideIcons.x, color: pal.muted, size: 19),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _formatOption(
                      ShareFormat.text,
                      LucideIcons.fileText,
                      'متن',
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: _formatOption(
                      ShareFormat.image,
                      LucideIcons.image,
                      'عکس',
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: _formatOption(
                      ShareFormat.textAndImage,
                      LucideIcons.layers,
                      'هر دو',
                    ),
                  ),
                ],
              ),
              if (_format != ShareFormat.text) ...[
                const SizedBox(height: 14),
                RepaintBoundary(
                  key: _cardKey,
                  child: ShareCardImage(card: widget.card),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _shareActionButton(
                      LucideIcons.share2,
                      'ارسال',
                      ShareAction.share,
                      filled: true,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: _shareActionButton(
                      LucideIcons.download,
                      'ذخیره',
                      ShareAction.save,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: _shareActionButton(
                      LucideIcons.copy,
                      'کپی',
                      ShareAction.copy,
                    ),
                  ),
                ],
              ),
              if (_busy) ...[
                const SizedBox(height: 12),
                const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _formatOption(ShareFormat format, IconData icon, String label) {
    final selected = _format == format;
    return Pressable(
      onTap: _busy ? null : () => setState(() => _format = format),
      child: AnimatedContainer(
        duration: Motion.pressUp,
        curve: Motion.spring,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? pal.cardC : pal.pillC,
          borderRadius: BorderRadius.circular(capR(48)),
          border: Border.all(
            color: selected ? pal.accent : pal.div,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Column(
          children: [
            AnimatedScale(
              scale: selected ? 1.12 : 1,
              duration: Motion.pressUp,
              curve: Motion.spring,
              child: AnimatedSlide(
                offset: selected ? const Offset(0, -0.06) : Offset.zero,
                duration: Motion.pressUp,
                curve: Motion.spring,
                child: Icon(
                icon,
                size: 21,
                color: selected ? pal.accent : pal.muted,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? pal.ink : pal.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shareActionButton(
    IconData icon,
    String label,
    ShareAction action, {
    bool filled = false,
  }) {
    final foreground = filled ? pal.bg : pal.ink;
    return Pressable(
      onTap: _busy ? null : () => _run(action),
      child: AnimatedContainer(
        duration: Motion.pressUp,
        curve: Motion.spring,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: filled ? pal.accent : pal.cardC,
          borderRadius: BorderRadius.circular(capR(46)),
          border: Border.all(color: filled ? pal.accent : pal.div),
        ),
        child: Column(
          children: [
            Icon(icon, size: 19, color: foreground),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
/// Custom capsule segmented control (replaces Material SegmentedButton):
/// one pill container; the selected option is a capsule of its own.
/// Used by the settings page and the share sheet.
Widget capsuleGroup<T>({
  required List<(T, String)> options,
  required T value,
  required ValueChanged<T> onChanged,
}) {
  return Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: pal.cardC,
      borderRadius: BorderRadius.circular(capR(56)),
    ),
    child: Row(
      children: [
        for (final o in options)
          Expanded(
            child: Pressable(
              onTap: () => onChanged(o.$1),
              child: AnimatedContainer(
                duration: Motion.base,
                curve: Motion.curve,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: value == o.$1 ? pal.sel : Colors.transparent,
                  borderRadius: BorderRadius.circular(capR(48)),
                ),
                child: Text(
                  o.$2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: value == o.$1 ? pal.bg : pal.ink,
                    fontWeight: value == o.$1
                        ? FontWeight.w700
                        : FontWeight.w400,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Category display metadata: id -> (icon, Persian title).
const catMeta = <String, (IconData, String)>{
  'health': (LucideIcons.activity, 'پزشکی و تندرستی'),
  'work': (LucideIcons.briefcase, 'پیشه و کار'),
  'money': (LucideIcons.wallet, 'پول و بازار'),
  'edu': (LucideIcons.award, 'آموزش و دانش'),
  'lang': (LucideIcons.messageSquare, 'سخن و نوشتار'),
  'home': (LucideIcons.house, 'خانه و خانواده'),
  'nature': (LucideIcons.sun, 'طبیعت و گیتی'),
  'faith': (LucideIcons.moon, 'باور و آیین'),
  'state': (LucideIcons.building2, 'کشور و داد'),
  'mind': (LucideIcons.zap, 'دل و اندیشه'),
  'time': (LucideIcons.clock, 'زمان و سنجش'),
  'travel': (LucideIcons.compass, 'سفر و جابه‌جایی'),
  'general': (LucideIcons.globe, 'همگانی'),
};

const catOrder = <String>[
  'health',
  'work',
  'money',
  'edu',
  'lang',
  'home',
  'nature',
  'faith',
  'state',
  'mind',
  'time',
  'travel',
  'general',
];

String faNum(Object n) {
  const d = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  return n.toString().split('').map((c) {
    final i = int.tryParse(c);
    return i == null ? (c == ',' ? '٬' : c) : d[i];
  }).join();
}

void main() => runApp(const SourenApp());

/// Independent Ario application entrypoint. Android launches this in a
/// dedicated FlutterActivity/FlutterEngine and task, not inside Souren.
@pragma('vm:entry-point')
void arioMain() {
  SettingsStore.fileName = 'ario_settings.json';
  AccountApi.identityScope = true;
  runApp(const SourenApp(initialArioMode: true));
}


class ArioLessonPage extends StatefulWidget {
  final int lesson;
  final String stageTitle;
  final String unitTitle;
  final List<Entry> words;
  final List<Entry> exercisePool;
  final List<ArioExercisePlan> exercises;
  final Future<void> Function(Set<String>, Set<String>)? onResult;
  final Future<void> Function() onComplete;
  final bool Function(bool correct)? onAnswer;
  const ArioLessonPage({super.key, required this.lesson, required this.stageTitle, required this.unitTitle, required this.words, required this.exercisePool, required this.exercises, this.onResult, this.onAnswer, required this.onComplete});
  @override
  State<ArioLessonPage> createState() => _ArioLessonPageState();
}

class _ArioLessonPageState extends State<ArioLessonPage> {
  int phase = 0, index = 0, recallIndex = 0, exerciseIndex = 0;
  int _correctStreak = 0;
  bool revealed = false, recallRevealed = false, _outOfLives = false;
  String? selectedAnswer;
  bool? exerciseCorrect;
  final TextEditingController typedAnswer = TextEditingController();
  final Set<String> reviewedWords = {}, missedWords = {};
  final Map<String, List<String>> _optionOrders = {};

  List<ArioExercisePlan> get activeExercises => widget.exercises.isNotEmpty
      ? widget.exercises
      : [for (final word in widget.words) ArioExercisePlan(id: 'review-${word.ar}', type: 'arabic_to_persian_choice', entryId: word.ar)];
  Map<String, Entry> get wordMap => {for (final entry in widget.exercisePool) entry.ar: entry};
  Entry get exerciseEntry => wordMap[activeExercises[exerciseIndex].entryId] ?? widget.words.first;

  String _normalizeRecallAnswer(String value) => value
      .replaceAll('\u064a', '\u06cc')
      .replaceAll('\u0643', '\u06a9')
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll(String.fromCharCode(0x200c), '')
      .trim();

  void _checkTypedRecall(Entry entry) {
    if (selectedAnswer != null || typedAnswer.text.trim().isEmpty) return;
    final correct = _normalizeRecallAnswer(typedAnswer.text) == _normalizeRecallAnswer(entry.ar);
    AppHaptics.answer(correct);
    setState(() {
      selectedAnswer = typedAnswer.text.trim();
      exerciseCorrect = correct;
      _correctStreak = correct ? _correctStreak + 1 : 0;
      reviewedWords.add(entry.ar);
      if (!correct) missedWords.add(entry.ar);
    });
    if (widget.onAnswer?.call(correct) == false && mounted) setState(() => _outOfLives = true);
  }

  @override
  void dispose() {
    typedAnswer.dispose();
    super.dispose();
  }

  List<String> _optionsFor(ArioExercisePlan exercise, Entry target) {
    return _optionOrders.putIfAbsent(exercise.id, () {
      final reverse = exercise.type == 'persian_to_arabic_recall';
      final meaningRecall = exercise.type == 'meaning_recall';
      final answer = reverse || meaningRecall ? target.ar : target.fa.first;
      final options = <String>{answer};
      final distractors = widget.exercisePool
          .where((candidate) => candidate.ar != target.ar && candidate.hasFa)
          .toList()
        ..shuffle();
      for (final candidate in distractors) {
        options.add(reverse || meaningRecall ? candidate.ar : candidate.fa.first);
        if (options.length >= 4) break;
      }
      return options.toList()..shuffle();
    });
  }

  void _rateRecall(bool remembered) {
    final entry = widget.words[recallIndex];
    reviewedWords.add(entry.ar);
    if (!remembered) missedWords.add(entry.ar);
    if (widget.onAnswer?.call(remembered) == false && mounted) { setState(() => _outOfLives = true); return; }
    if (recallIndex + 1 < widget.words.length) {
      setState(() { recallIndex++; recallRevealed = false; });
    } else {
      setState(() { phase = 2; exerciseIndex = 0; selectedAnswer = null; exerciseCorrect = null; });
    }
  }

  Future<void> _leaveOutOfLives() async {
    await widget.onResult?.call(reviewedWords, missedWords);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _finish() async {
    await widget.onResult?.call(reviewedWords, missedWords);
    await widget.onComplete();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final entry = phase == 0 ? widget.words[index] : phase == 1 ? widget.words[recallIndex] : exerciseEntry;
    final exercise = phase == 2 ? activeExercises[exerciseIndex] : null;
    final reverse = exercise?.type == 'persian_to_arabic_recall';
    final meaningRecall = exercise?.type == 'meaning_recall';
    final options = exercise == null || reverse == true ? const <String>[] : _optionsFor(exercise, entry);
    final progress = phase == 0
        ? index / (widget.words.length * 3)
        : phase == 1
            ? (widget.words.length + recallIndex) / (widget.words.length * 3)
            : (widget.words.length * 2 + exerciseIndex + (selectedAnswer == null ? 0 : 1)) / (widget.words.length * 2 + activeExercises.length);
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(22, 12, 22, 24), child: Column(children: [
        Row(children: [
          Expanded(child: Text('${widget.stageTitle} · ${widget.unitTitle} · درس ${faNum(widget.lesson)}', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700, fontSize: 16))),
          Text(phase == 0 ? 'آموزش' : phase == 1 ? 'یادآوری' : 'تمرین', style: TextStyle(color: pal.muted, fontSize: 12)),
          const SizedBox(width: 12),
          Pressable(onTap: () => Navigator.of(context).pop(), child: Icon(LucideIcons.arrowLeft, color: pal.ink, size: 24)),
        ]),
        const SizedBox(height: 14),
        ClipRRect(borderRadius: BorderRadius.circular(capR(7)), child: LinearProgressIndicator(value: progress.clamp(0.0, 1.0).toDouble(), minHeight: 7, backgroundColor: pal.div, color: pal.sel)),
        const SizedBox(height: 12),
        Expanded(child: SingleChildScrollView(child: Column(children: [
          if (phase == 0)
            Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30), decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(58))), child: Column(children: [
              Text('واژهٔ ${faNum(index + 1)} از ${faNum(widget.words.length)}', style: TextStyle(color: pal.sel, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text('واژهٔ عربی', style: TextStyle(color: pal.muted, fontSize: 13)),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(child: Text(entry.ar, style: TextStyle(color: pal.ink, fontSize: 36, fontWeight: FontWeight.w800))),
                ArioWordAudioButton(wordId: entry.ar, enabled: SettingsStore.current.soundEnabled, color: pal.sel),
              ]),
              const SizedBox(height: 18),
              if (revealed) ...[
                Divider(color: pal.div), const SizedBox(height: 10),
                Text('برابر فارسی', style: TextStyle(color: pal.muted, fontSize: 13)),
                const SizedBox(height: 8),
                Text(entry.fa.join('، '), textAlign: TextAlign.center, style: TextStyle(color: pal.sel, fontSize: 20, fontWeight: FontWeight.w700, height: 1.6)),
              ] else Text('پیش از دیدن پاسخ، معنی واژه را به یاد بیاور.', textAlign: TextAlign.center, style: TextStyle(color: pal.muted, height: 1.7)),
            ]))
          else if (phase == 1)
            Container(width: double.infinity, padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(48))), child: Column(children: [
              Text('واژهٔ ${faNum(recallIndex + 1)} از ${faNum(widget.words.length)}', style: TextStyle(color: pal.sel, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Text('معادل فارسی را ببین و شکل عربی را از حافظه به یاد بیاور.', textAlign: TextAlign.center, style: TextStyle(color: pal.muted, height: 1.7)),
              const SizedBox(height: 12),
              Text(entry.fa.join('، '), textAlign: TextAlign.center, style: TextStyle(color: pal.ink, fontSize: 22, fontWeight: FontWeight.w800, height: 1.7)),
              if (recallRevealed) ...[
                const SizedBox(height: 16),
                Divider(color: pal.div),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(entry.ar, style: TextStyle(color: pal.sel, fontSize: 28, fontWeight: FontWeight.w800)),
                  ArioWordAudioButton(wordId: entry.ar, enabled: SettingsStore.current.soundEnabled, color: pal.sel),
                ]),
              ],
            ]))
          else
            AnswerCelebration(
              trigger: exerciseCorrect == true ? exerciseIndex + 1 : 0,
              streak: _correctStreak,
              accent: pal.accent, secondary: pal.sel, foreground: pal.ink, surface: pal.bg,
              child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22), decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(48))), child: Column(children: [
              Text('تمرین ${faNum(exerciseIndex + 1)} از ${faNum(activeExercises.length)}', style: TextStyle(color: pal.sel, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Text(meaningRecall == true ? 'این تعریف به کدام واژه مربوط است؟' : reverse == true ? 'معادل عربی این واژه کدام است؟' : 'معادل فارسی این واژه کدام است؟', style: TextStyle(color: pal.muted, fontSize: 13)),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(child: Text(meaningRecall == true ? (entry.concept.isNotEmpty ? entry.concept : entry.fa.join('، ')) : reverse == true ? entry.fa.join('، ') : entry.ar, textAlign: TextAlign.center, style: TextStyle(color: pal.ink, fontSize: meaningRecall == true ? 17 : 30, height: 1.8, fontWeight: FontWeight.w800))),
                if (meaningRecall != true && reverse != true)
                  ArioWordAudioButton(wordId: entry.ar, enabled: SettingsStore.current.soundEnabled, color: pal.sel),
              ]),
              const SizedBox(height: 16),
              if (reverse) ...[
                TextField(
                  controller: typedAnswer,
                  enabled: selectedAnswer == null,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: pal.ink, fontSize: 18),
                  decoration: InputDecoration(
                    hintText: 'واژهٔ عربی را بنویسید',
                    filled: true,
                    fillColor: pal.pillC,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(capR(28)), borderSide: BorderSide(color: pal.div)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(capR(28)), borderSide: BorderSide(color: pal.div)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: OutlinedButton(
                  onPressed: selectedAnswer == null ? () => _checkTypedRecall(entry) : null,
                  child: const Text('بررسی پاسخ'),
                )),
              ] else
                for (final choice in options) Padding(padding: const EdgeInsets.only(bottom: 8), child: Pressable(
                  onTap: selectedAnswer == null ? () {
                    final correct = choice == (meaningRecall == true ? entry.ar : entry.fa.first);
                    AppHaptics.answer(correct);
                    setState(() {
                      selectedAnswer = choice; exerciseCorrect = correct;
                      _correctStreak = correct ? _correctStreak + 1 : 0;
                      reviewedWords.add(entry.ar);
                      if (!correct) missedWords.add(entry.ar);
                    });
                    if (widget.onAnswer?.call(correct) == false && mounted) setState(() => _outOfLives = true);
                  } : null,
                  child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                    decoration: BoxDecoration(color: selectedAnswer == choice && exerciseCorrect == true ? pal.sel : pal.pillC, borderRadius: BorderRadius.circular(capR(28)), border: Border.all(color: selectedAnswer == choice && exerciseCorrect != true ? pal.accent : pal.div)),
                    child: Text(choice, textAlign: TextAlign.center, style: TextStyle(color: selectedAnswer == choice ? (exerciseCorrect == true ? pal.bg : pal.accent) : pal.ink, fontWeight: FontWeight.w600))),
                )),
              if (selectedAnswer != null)
                Text(exerciseCorrect == true ? 'پاسخ درست است.' : 'پاسخ درست: ${reverse == true || meaningRecall == true ? entry.ar : entry.fa.first}', textAlign: TextAlign.center, style: TextStyle(color: exerciseCorrect == true ? pal.sel : pal.accent, fontWeight: FontWeight.w700)),
              if (_outOfLives)
                Padding(padding: const EdgeInsets.only(top: 12), child: Text('جان‌هایت تمام شد؛ این مرحله متوقف شد.', textAlign: TextAlign.center, style: TextStyle(color: pal.accent, fontWeight: FontWeight.w800))),
            ]))),
        ]))),
        const SizedBox(height: 12),
        if (_outOfLives)
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _leaveOutOfLives, child: const Text('پایان مرحله')))
        else if (phase == 1 && recallRevealed)
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => _rateRecall(false), child: const Text('نیاز به مرور'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(onPressed: () => _rateRecall(true), child: const Text('یادم بود'))),
          ])
        else
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: phase == 0
                ? () {
                    if (!revealed) { setState(() => revealed = true); }
                    else if (index + 1 < widget.words.length) { setState(() { index++; revealed = false; }); }
                    else { setState(() { phase = 1; recallIndex = 0; recallRevealed = false; typedAnswer.clear(); }); }
                  }
                : phase == 1
                    ? () => setState(() => recallRevealed = true)
                    : selectedAnswer == null
                        ? null
                        : exerciseIndex + 1 < activeExercises.length
                            ? () => setState(() { exerciseIndex++; selectedAnswer = null; exerciseCorrect = null; typedAnswer.clear(); })
                            : _finish,
            child: Text(phase == 0
                ? (!revealed ? 'نمایش پاسخ' : index + 1 < widget.words.length ? 'واژهٔ بعدی' : 'رفتن به یادآوری')
                : phase == 1
                    ? 'نمایش پاسخ'
                    : selectedAnswer == null ? 'یک پاسخ را انتخاب کنید' : exerciseIndex + 1 < activeExercises.length ? 'سؤال بعدی' : 'پایان درس'),
          )),
      ]))),
    ));
  }
}

enum ArioChallengeMode { speed, ghostBattle }

class ArioSpeedChallengePage extends StatefulWidget {
  final List<Entry> entries;
  final int initialBestStreak;
  final ValueChanged<int>? onBestStreak;
  final ArioChallengeMode mode;
  final int initialBattleBest;
  final List<int> initialBattleTrack;
  final ValueChanged<List<int>>? onBattleCompleted;
  const ArioSpeedChallengePage({
    super.key,
    required this.entries,
    this.initialBestStreak = 0,
    this.onBestStreak,
    this.mode = ArioChallengeMode.speed,
    this.initialBattleBest = 0,
    this.initialBattleTrack = const <int>[],
    this.onBattleCompleted,
  });

  @override
  State<ArioSpeedChallengePage> createState() => _ArioSpeedChallengePageState();
}

class _ArioSpeedChallengePageState extends State<ArioSpeedChallengePage> {
  Timer? _timer;
  int _seconds = 30;
  int _score = 0;
  int _streak = 0;
  int _bestStreak = 0;
  int _question = 0;
  String? _selected;
  bool? _correct;
  final Map<int, List<String>> _questionOptions = {};
  bool _running = false;
  bool _finished = false;
  final List<int> _runTrack = [];

  @override
  void initState() {
    super.initState();
    _bestStreak = widget.initialBestStreak;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Entry? get _current => widget.entries.isEmpty ? null : widget.entries[_question % widget.entries.length];

  List<String> get _options {
    return _questionOptions.putIfAbsent(_question, () {
      final current = _current;
      if (current == null) return const <String>[];
      final choices = <String>{current.fa.first};
      final distractors = widget.entries
          .where((entry) => entry.ar != current.ar && entry.fa.isNotEmpty)
          .toList()
        ..shuffle();
      for (final candidate in distractors) {
        choices.add(candidate.fa.first);
        if (choices.length >= 4) break;
      }
      return choices.toList()..shuffle();
    });
  }

  void _finishRun() {
    if (!_running || _finished) return;
    _timer?.cancel();
    setState(() {
      _seconds = 0;
      _running = false;
      _finished = true;
    });
    if (widget.mode == ArioChallengeMode.ghostBattle) {
      widget.onBattleCompleted?.call(List<int>.unmodifiable(_runTrack));
    }
  }

  void _start() {
    if (widget.entries.isEmpty) return;
    _timer?.cancel();
    setState(() {
      _seconds = 30;
      _score = 0;
      _streak = 0;
      _question = 0;
      _questionOptions.clear();
      _runTrack.clear();
      _selected = null;
      _correct = null;
      _running = true;
      _finished = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_seconds <= 1) {
        _finishRun();
      } else {
        setState(() => _seconds--);
      }
    });
  }

  void _answer(String answer) {
    if (!_running || _selected != null) return;
    final current = _current;
    if (current == null) return;
    final correct = current.fa.contains(answer);
    AppHaptics.answer(correct);
    setState(() {
      _selected = answer;
      _correct = correct;
      if (correct) {
        _score++;
        _streak++;
        if (_streak > _bestStreak) {
          _bestStreak = _streak;
          widget.onBestStreak?.call(_bestStreak);
        }
      } else {
        _streak = 0;
      }
      _runTrack.add(_score);
    });
  }

  void _next() {
    if (!_running || _selected == null) return;
    setState(() {
      _question++;
      _selected = null;
      _correct = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    final trackBest = widget.initialBattleTrack.isEmpty ? 0 : widget.initialBattleTrack.last;
    final previousBattleBest = widget.initialBattleBest > trackBest ? widget.initialBattleBest : trackBest;
    final battleQuestionScore = widget.initialBattleTrack.isEmpty
        ? 0
        : widget.initialBattleTrack[_question.clamp(0, widget.initialBattleTrack.length - 1).toInt()];
    final isGhostBattle = widget.mode == ArioChallengeMode.ghostBattle;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: pal.bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
            child: Column(children: [
              Row(children: [
                Expanded(child: Text(isGhostBattle ? 'نبرد شبح' : 'نبرد سرعتی', style: TextStyle(color: pal.ink, fontSize: 18, fontWeight: FontWeight.w800))),
                Pressable(onTap: () => Navigator.of(context).maybePop(), child: Icon(LucideIcons.arrowLeft, color: pal.ink, size: 23)),
                if (_running || _finished) ...[
                  const SizedBox(width: 12),
                  Text('${faNum(_seconds)} ثانیه', style: TextStyle(color: _seconds <= 8 ? pal.accent : pal.sel, fontWeight: FontWeight.w800)),
                ],
              ]),
              const SizedBox(height: 12),
              if (!_running && !_finished) ...[
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        Icon(isGhostBattle ? LucideIcons.target : LucideIcons.zap, color: pal.sel, size: 42),
                        const SizedBox(height: 8),
                        Text('۳۰ ثانیه؛ تا می‌توانی درست پاسخ بده', textAlign: TextAlign.center, style: TextStyle(color: pal.ink, fontSize: 19, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text(isGhostBattle
                            ? 'در ۳۰ ثانیه پاسخ بده و نتیجهٔ هر پرسش را با همان بخش از بهترین اجرای قبلی خودت مقایسه کن.'
                            : 'هر پاسخ درست امتیاز می‌دهد؛ پاسخ‌های درست پیاپی رکوردت را می‌سازند.', textAlign: TextAlign.center, style: TextStyle(color: pal.muted, height: 1.8, fontSize: 12.5)),
                        const SizedBox(height: 8),
                        Text('بهترین زنجیره: ${faNum(_bestStreak)}', style: TextStyle(color: pal.sel, fontWeight: FontWeight.w700)),
                        if (isGhostBattle) Text('رکورد قبلی خودت: ${faNum(previousBattleBest)}', style: TextStyle(color: pal.muted, fontSize: 12)),
                        const SizedBox(height: 12),
                        Pressable(
                          onTap: widget.entries.isEmpty ? null : _start,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: widget.entries.isEmpty ? pal.pillC : pal.sel,
                              borderRadius: BorderRadius.circular(capR(48)),
                            ),
                            child: Text(
                              isGhostBattle ? 'شروع نبرد شبح' : 'شروع نبرد',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: widget.entries.isEmpty ? pal.muted : pal.bg,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else if (_finished) ...[
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.award, color: pal.sel, size: 48),
                        const SizedBox(height: 12),
                        Text(isGhostBattle ? 'پایان نبرد شبح' : 'پایان نبرد', style: TextStyle(color: pal.ink, fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        Text('امتیاز: ${faNum(_score)}', style: TextStyle(color: pal.sel, fontSize: 30, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 8),
                        Text('بهترین زنجیرهٔ پاسخ درست: ${faNum(_bestStreak)}', style: TextStyle(color: pal.muted)),
                        if (isGhostBattle) ...[
                          const SizedBox(height: 6),
                          Text('رکورد قبلی خودت: ${faNum(previousBattleBest)}', style: TextStyle(color: pal.muted, fontSize: 12)),
                          Text(_score > previousBattleBest ? 'رکورد شخصی تازه‌ای ثبت شد.' : 'این اجرا با رکورد قبلی خودت مقایسه شد.', style: TextStyle(color: pal.sel, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 10),
                          Text('پاداش این نبرد: ۲۰ امتیاز و ۱۰ سکه', style: TextStyle(color: pal.accent, fontWeight: FontWeight.w800)),
                        ],
                        const SizedBox(height: 22),
                        Pressable(
                          onTap: _start,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: pal.sel,
                              borderRadius: BorderRadius.circular(capR(48)),
                            ),
                            child: Text(
                              'تلاش دوباره',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: pal.bg, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else if (current != null) ...[
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      children: [
                        Row(children: [
                          Expanded(child: Text('امتیاز ${faNum(_score)}', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800))),
                          Text('پیاپی ${faNum(_streak)}', style: TextStyle(color: pal.sel, fontWeight: FontWeight.w700)),
                        ]),
                        if (isGhostBattle) ...[
                          const SizedBox(height: 6),
                          Row(children: [
                            Expanded(child: Text('امتیاز اجرای تو', style: TextStyle(color: pal.muted, fontSize: 11))),
                            Text('رکورد قبلی در این پرسش: ${faNum(battleQuestionScore)}', style: TextStyle(color: pal.sel, fontSize: 11, fontWeight: FontWeight.w700)),
                          ]),
                        ],
                        const SizedBox(height: 12),
                        ClipRRect(borderRadius: BorderRadius.circular(capR(7)), child: LinearProgressIndicator(value: _seconds / 30, minHeight: 7, backgroundColor: pal.div, color: pal.sel)),
                        const SizedBox(height: 16),
                        AnswerCelebration(
                          trigger: _correct == true ? _question + 1 : 0,
                          streak: _streak,
                          points: _correct == true ? 1 : 0,
                          accent: pal.accent, secondary: pal.sel, foreground: pal.ink, surface: pal.bg,
                          child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30), decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(50))), child: Column(children: [
                          Text(isGhostBattle ? 'این واژه را درست معنی کن و از رکورد قبلی خودت جلو بزن.' : 'معنی درست این واژه کدام است؟', style: TextStyle(color: pal.muted, fontSize: 13)),
                          const SizedBox(height: 18),
                          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Flexible(child: Text(current.ar, style: TextStyle(color: pal.ink, fontSize: 34, fontWeight: FontWeight.w900))),
                            ArioWordAudioButton(wordId: current.ar, enabled: SettingsStore.current.soundEnabled, color: pal.sel),
                          ]),
                        ]))),
                        const SizedBox(height: 14),
                        for (final option in _options)
                          Padding(padding: const EdgeInsets.only(bottom: 8), child: Pressable(
                            onTap: _selected == null ? () => _answer(option) : null,
                            child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), decoration: BoxDecoration(
                              color: _selected == option && _correct == true ? pal.sel : pal.cardC,
                              borderRadius: BorderRadius.circular(capR(36)),
                              border: Border.all(color: _selected == option && _correct != true ? pal.accent : pal.div),
                            ), child: Text(option, textAlign: TextAlign.center, style: TextStyle(color: _selected == option ? (_correct == true ? pal.bg : pal.accent) : pal.ink, fontWeight: FontWeight.w700))),
                          )),
                        if (_selected != null) ...[
                          const SizedBox(height: 4),
                          Text(_correct == true ? 'درست بود!' : 'پاسخ درست: ${current.fa.join('، ')}', style: TextStyle(color: _correct == true ? pal.sel : pal.accent, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 10),
                          SizedBox(width: double.infinity, child: FilledButton(onPressed: _next, child: const Text('سؤال بعدی'))),
                        ],
                      ],
                    ),
                  ),
                ),
              ] else ...[
                const Expanded(child: Center(child: Text('برای این نبرد هنوز واژه‌ای در دسترس نیست.'))),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class ArioLogo extends StatelessWidget {
  final double width;
  final Color? color;
  const ArioLogo({super.key, required this.width, this.color});

  @override
  Widget build(BuildContext context) {
    const ratio = 646.29 / 432.87;
    return SizedBox(
      width: width,
      height: width / ratio,
      child: SvgPicture.asset(
        'assets/branding/ario-logo.svg',
        width: width,
        height: width / ratio,
        fit: BoxFit.contain,
        colorFilter: ColorFilter.mode(color ?? pal.ink, BlendMode.srcIn),
      ),
    );
  }
}

class SourenApp extends StatefulWidget {
  final bool initialArioMode;
  const SourenApp({super.key, this.initialArioMode = false});
  @override
  State<SourenApp> createState() => _SourenAppState();
}

class _SourenAppState extends State<SourenApp> {
  bool ready = false;

  @override
  void initState() {
    super.initState();
    SettingsStore.ensureLoaded().then((_) {
      if (mounted) setState(() => ready = true);
    });
    SettingsStore.revision.addListener(_onSettings);
  }

  void _onSettings() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    SettingsStore.revision.removeListener(_onSettings);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = SettingsStore.current;
    pal = st.dark ? Pal.dark : Pal.light;
    return MaterialApp(
      title: 'سورن',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Abar',
        brightness: st.dark ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor: pal.bg,
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {TargetPlatform.android: SpringPageTransitionsBuilder()},
        ),
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: pal.sel,
          selectionColor: pal.sel.withValues(alpha: 0.3),
          selectionHandleColor: pal.sel,
        ),
        progressIndicatorTheme: ProgressIndicatorThemeData(color: pal.sel),
        textTheme: TextTheme(
          bodyMedium: TextStyle(color: pal.ink, fontSize: 15),
          bodySmall: TextStyle(color: pal.muted, fontSize: 13),
        ),
      ),
      builder: (context, child) => AnimatedTheme(
        data: Theme.of(context),
        duration: Motion.slow,
        curve: Motion.curve,
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(st.textScale)),
          child: Directionality(
            textDirection: st.direction == 'ltr'
                ? TextDirection.ltr
                : TextDirection.rtl,
            child: child!,
          ),
        ),
      ),
      home: AnimatedSwitcher(
        duration: Motion.base,
        transitionBuilder: enterTransition,
        child: ready
            ? KeyedSubtree(key: const ValueKey('shell'), child: Shell(initialArioMode: widget.initialArioMode))
            : KeyedSubtree(
                key: const ValueKey('loading'),
                child: Scaffold(
                  body: Center(
                    child: widget.initialArioMode
                        ? ArioLogo(width: 190, color: pal.ink)
                        : const SourenLogo(width: 190),
                  ),
                ),
              ),
      ),
    );
  }
}

/// The complete official Souren wordmark, revealed as a filled silhouette.
class SourenLogo extends StatefulWidget {
  final double width;
  final bool animate;
  final Color? color;
  const SourenLogo({
    super.key,
    required this.width,
    this.animate = true,
    this.color,
  });

  @override
  State<SourenLogo> createState() => _SourenLogoState();
}

class _SourenLogoState extends State<SourenLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.slow,
    value: widget.animate ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const ratio = 980.05 / 291.68;
    final height = widget.width / ratio;
    return SizedBox(
      width: widget.width,
      height: height,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _SourenLogoPainter(
            progress: widget.animate
                ? Motion.curve.transform(_controller.value)
                : 1.0,
            color: widget.color ?? pal.ink,
          ),
        ),
      ),
    );
  }
}

class _SourenLogoPainter extends CustomPainter {
  final double progress;
  final Color color;
  _SourenLogoPainter({required this.progress, required this.color});

  static const Size _viewBox = Size(980.05, 291.68);
  static final List<Path> _paths = [
    parseSvgPathData(
      'M932.05,27.17v96.3c0,13.24-10.77,24-24,24h-11.67c-13.23,0-24-10.76-24-24V51.22h-48v72.25c0,13.24-10.76,24-24,24h-12.79c-13.24,0-24-10.76-24-24V36.44h-48v72.99c-23.25,12.09-83.09,38.04-168.41,38.04h-.05V57.91c0-14.89-6.73-28.68-18.46-37.84-11.73-9.16-26.74-12.34-41.19-8.73l-29.94,7.49c-32.16,8.03-54.62,36.8-54.62,69.94v58.7c0,26.47,21.53,48,48,48h48.21v31.71c-.16.33-.44.73-.68,1-15.06,5.91-43.77,15.5-71.53,15.5v48c34.33,0,67.81-10.41,89.85-19.13,17.59-6.96,30.36-25.74,30.36-44.64v-32.44h.05c82.82,0,144.23-21.58,177.52-36.98,12.32,22.04,35.89,36.98,62.89,36.98h12.79c18.42,0,35.25-6.95,48-18.38,12.75,11.43,29.58,18.38,48,18.38h11.67c39.7,0,72-32.3,72-72V27.17h-48ZM499.13,147.47h-48.21v-58.7c0-11.08,7.51-20.69,18.26-23.38l29.95-7.48v89.56Z',
    ),
    parseSvgPathData(
      'M268.56,290.86v-48c28.17,0,57.32-9.87,72.19-15.76l.02-200.75h48v200.74c0,19.82-11.91,37.34-30.35,44.64-22.05,8.73-55.53,19.13-89.85,19.13Z',
    ),
    parseSvgPathData(
      'M144.26,290.86h-24.05c-21.45,0-45.04-4.06-70.11-12.08C20.13,269.21,0,241.64,0,210.19V51.22h48v158.98c0,10.48,6.71,19.67,16.71,22.87,20.06,6.41,39.25,9.8,55.5,9.8h24.05c16.25,0,35.44-3.39,55.5-9.8,9.99-3.19,16.71-12.38,16.71-22.87V26.35h48v183.85c0,31.45-20.13,59.01-50.09,68.59-25.07,8.01-48.66,12.08-70.11,12.08Z',
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _viewBox.width, size.height / _viewBox.height);
    final reveal = progress.clamp(0.0, 1.0);
    canvas.clipRect(Rect.fromLTWH(
      _viewBox.width * (1 - reveal),
      0,
      _viewBox.width * reveal,
      _viewBox.height,
    ));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    for (final path in _paths) {
      canvas.drawPath(path, paint);
    }
    canvas.drawRect(
      const Rect.fromLTWH(108.18, 0, 48.1, 48.1),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SourenLogoPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Soft fade + gentle rise, staggered by [index] for list items only.
/// Tab switches are intentionally immediate; only the home search expansion
/// keeps its spring animation.
class Enter extends StatelessWidget {
  final int index;
  final Widget child;
  const Enter({super.key, required this.index, required this.child});
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.base + Duration(milliseconds: (index % 10) * 22),
      curve: Motion.curve,
      builder: (_, v, c) => Transform.translate(
        offset: Offset(0, 12 * (1 - v)),
        child: Transform.scale(scale: 0.975 + (0.025 * v), child: c),
      ),
      child: child,
    );
  }
}

class Shell extends StatefulWidget {
  final bool initialArioMode;
  const Shell({super.key, this.initialArioMode = false});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with TickerProviderStateMixin {
  Dictionary? dict;
  Settings settings = SettingsStore.current;
  Set<String> favorites = {};
  Set<String> liked = {};
  List<(String, String)> proverbs = const [];
  Categories categories = const Categories({});
  int learnedWords = 0;
  int learnedCorrections = 0;
  int tab = 0;
  // Geometry tracking for the original v0.4.1 expanding navigation bar.
  final List<GlobalKey> _tabKeys = List.generate(6, (_) => GlobalKey());
  final GlobalKey _navStackKey = GlobalKey();
  double _indLeft = 0;
  double _indWidth = 0;
  String query = '';
  int _homeCollection = 0; // words, proverbs, poets, books
  bool _homeCollectionMenuOpen = false;
  Future<List<Map<String, dynamic>>>? _homePoets;
  Future<List<Map<String, dynamic>>>? _homePoems;
  Future<List<Map<String, dynamic>>>? _homeBooks;
  Future<List<Map<String, dynamic>>>? _savedBookCatalog;
  int _likedFilter = 0; // words, proverbs, poems, books, roots
  int _favoritesFilter = 0; // words, proverbs, poems, books, roots
  final ValueNotifier<int> _savedFilterDirection = ValueNotifier<int>(1);
  late final AnimationController _savedFilterDrag = AnimationController.unbounded(vsync: this)
    ..addListener(() { if (mounted) setState(() {}); });
  late final AnimationController _metricDrag = AnimationController.unbounded(vsync: this)
    ..addListener(() { if (mounted) setState(() {}); });

  // Search focus state (home): the word column expands and the back control appears.
  final _searchCtl = TextEditingController();
  final _searchFocus = FocusNode();
  bool _searchFocused = false;
  Map<String, dynamic>? accountUser;
  bool accountBusy = false;
  Timer? _energyTicker;

  bool arioEnabled = false;
  bool dbSyncing = false;
  bool arioMode = false;
  bool ganjoorPackInstalled = false;
  bool ganjoorPackBusy = false;
  int ganjoorPackReceived = 0;
  int ganjoorPackTotal = 0;
  final Set<int> arioCompletedLessons = {};
  ArioCurriculum? arioCurriculum;
  final Set<String> arioKnownWords = {};
  final Set<String> arioReviewWords = {};
  final Set<String> arioCompletedWritingLessons = {};
  final Map<String, int> arioWritingReviewDue = {};
  ArioGamificationState arioGame = ArioGamificationState();
  ArioLabState arioLab = ArioLabState();
  int arioLastLesson = 0;
  int arioQuizIndex = 0;
  int arioBestStreak = 0;
  int arioCorrectStreak = 0;
  String? arioSelectedAnswer;
  bool? arioAnswerCorrect;
  String? _pendingWidgetAction;

  @override
  void initState() {
    super.initState();
    arioMode = widget.initialArioMode;
    SharedFiles.setWidgetActionHandler(_handleWidgetAction);
    _searchFocus.addListener(() {
      if (mounted) setState(() => _searchFocused = _searchFocus.hasFocus);
    });
    _energyTicker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted || dict == null) return;
      final previous = arioGame.energy;
      arioGame.refreshEnergy();
      if (arioGame.energy != previous) {
        setState(() {});
        _saveArioProgress();
      }
    });
    _load();
    _loadArioState();
    _loadGanjoorPackState();
  }

  Future<void> _loadArioState() async {
    final enabled = await SharedFiles.isArioLauncherEnabled();
    if (mounted) setState(() => arioEnabled = enabled);
  }

  Future<void> _setArioState(bool value) async {
    try {
      final enabled = await SharedFiles.setArioLauncherEnabled(value);
      if (mounted) setState(() => arioEnabled = enabled);
    } catch (_) {
      if (!mounted) return;
      showTopBanner(context, title: 'ناموفق', message: 'تغییر وضعیت آریو انجام نشد');
    }
  }

  @override
  void dispose() {
    SharedFiles.clearWidgetActionHandler();
    _searchCtl.dispose();
    _searchFocus.dispose();
    _energyTicker?.cancel();
    _savedFilterDirection.dispose();
    _savedFilterDrag.dispose();
    _metricDrag.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final d = await Dictionary.load(allowLocalUpdate: !widget.initialArioMode);
    final curriculum = await ArioCurriculum.load();
    final s = await SettingsStore.ensureLoaded();
    final cats = await Categories.load();
    final loadedProverbs = await Proverbs.load();
    final fav = widget.initialArioMode ? null : await SharedFiles.readJson('favorites.json');
    final lk = widget.initialArioMode ? null : await SharedFiles.readJson('liked.json');
    final learned = widget.initialArioMode ? null : await SharedFiles.readJson('learned.json');
    final ario = await SharedFiles.readJson('ario_learning.json');
    final savedGame = ArioGamificationState.fromJson(ario?['gamification']);
    final savedLab = ArioLabState.fromJson(ario?['lab']);
    final energyBeforeRefresh = savedGame.energy;
    savedGame.refreshEnergy();
    if (!mounted) return;
    setState(() {
      dict = d;
      arioGame = savedGame;
      arioLab = savedLab;
      arioCurriculum = curriculum;
      settings = s;
      categories = cats;
      proverbs = loadedProverbs;
      if (fav != null && fav['words'] is List) {
        favorites = (fav['words'] as List).map((e) => e.toString()).toSet();
      }
      if (lk != null && lk['words'] is List) {
        liked = (lk['words'] as List).map((e) => e.toString()).toSet();
      }
      if (learned != null) {
        learnedWords = ((learned['counts'] as Map?) ?? {}).length;
        learnedCorrections = ((learned['history'] as List?) ?? []).length;
      }
      if (ario != null) {
        arioCompletedLessons.clear();
        final savedLessons = ((ario['completedLessons'] as List?) ?? []).map((e) => (e as num).toInt()).toSet();
        if (ario['curriculumVersion'] == 4) {
          final savedStages = ((ario['completedStages'] as List?) ?? []).map((e) => (e as num).toInt()).toSet();
          arioCompletedLessons.addAll(savedStages.where((stage) => stage >= 1 && stage <= curriculum.stages.length).map((stage) => stage - 1));
        } else if (ario['curriculumVersion'] == 3) {
          final savedDifficultyLevels = ((ario['completedStages'] as List?) ?? []).map((e) => (e as num).toInt()).toSet();
          for (final stage in curriculum.stages) {
            final covered = List<int>.generate(stage.difficultyMax - stage.difficultyMin + 1, (i) => stage.difficultyMin + i).every(savedDifficultyLevels.contains);
            if (covered) arioCompletedLessons.add(stage.level - 1);
          }
        } else if (ario['curriculumVersion'] == 2) {
          arioCompletedLessons.addAll(savedLessons.where((level) => level >= 0 && level < 100));
        } else {
          final totalWords = d.entries.where((entry) => entry.hasFa).length;
          for (var level = 0; level < 100; level++) {
            final start = (level * totalWords / 100).floor();
            final end = ((level + 1) * totalWords / 100).ceil();
            final fullyCovered = start < end && List<int>.generate(end - start, (i) => start + i).every((wordIndex) => savedLessons.contains(wordIndex ~/ 12));
            if (fullyCovered) arioCompletedLessons.add(level);
          }
          final oldLast = (ario['lastLesson'] as num?)?.toInt() ?? 0;
          arioLastLesson = totalWords == 0 ? 0 : ((oldLast * 12 * 100) / totalWords).floor().clamp(0, 99).toInt();
        }
        arioKnownWords..clear()..addAll(((ario['knownWords'] as List?) ?? []).map((e) => e.toString()));
        arioReviewWords..clear()..addAll(((ario['reviewWords'] as List?) ?? []).map((e) => e.toString()));
        arioCompletedWritingLessons..clear()..addAll(((ario['completedWritingLessons'] as List?) ?? []).map((e) => e.toString()));
        arioWritingReviewDue
          ..clear()
          ..addEntries((((ario['writingReviewDue'] as Map?) ?? {}).entries).map(
            (entry) => MapEntry(entry.key.toString(), (entry.value as num).toInt()),
          ));
        if (ario['curriculumVersion'] == 2) {
          arioLastLesson = ((ario['lastLesson'] as num?)?.toInt() ?? 0).clamp(0, (curriculum.stages.length - 1).clamp(0, 999999)).toInt();
        } else if (ario['curriculumVersion'] == 3) {
          final oldLast = (ario['lastLesson'] as num?)?.toInt() ?? 0;
          arioLastLesson = curriculum.stages.isEmpty ? 0 : ((oldLast * curriculum.stages.length) / 100).floor().clamp(0, curriculum.stages.length - 1).toInt();
        } else if (ario['curriculumVersion'] == 4) {
          arioLastLesson = ((ario['lastLesson'] as num?)?.toInt() ?? 0).clamp(0, (curriculum.stages.length - 1).clamp(0, 999999)).toInt();
        }
        arioQuizIndex = (ario['quizIndex'] as num?)?.toInt() ?? 0;
        arioBestStreak = (ario['bestStreak'] as num?)?.toInt() ?? 0;
      }
      arioLab.ensureWords({...arioKnownWords, ...arioReviewWords});
      arioGame.refreshAchievements(
        knownWords: arioKnownWords.length,
        completedLessons: arioCompletedLessons.length + arioCompletedWritingLessons.length,
      );
    });
    if (savedGame.energy != energyBeforeRefresh) await _saveArioProgress();
    if (!widget.initialArioMode) _syncDictionary(d);
    await _refreshWidgetSnapshot(d);
    if (!mounted) return;
    final initialWidgetAction = await SharedFiles.consumeWidgetAction();
    if (!mounted) return;
    if (initialWidgetAction != null) _handleWidgetAction(initialWidgetAction);
    final pendingWidgetAction = _pendingWidgetAction;
    _pendingWidgetAction = null;
    if (pendingWidgetAction != null) _handleWidgetAction(pendingWidgetAction);
    // Widget launches use only the saved local snapshot and never trigger account/network work.
    if (initialWidgetAction == null && pendingWidgetAction == null) _restoreAccount();
  }

  bool _dictSyncDone = false;
  Future<void> _syncDictionary(Dictionary current) async {
    if (_dictSyncDone) return;
    _dictSyncDone = true;
    final updated = await DictionarySync.syncWeekly(current);
    if (updated && mounted) {
      final refreshed = await Dictionary.load();
      if (!mounted) return;
      setState(() => dict = refreshed);
      await _refreshWidgetSnapshot(refreshed);
    }
  }

  Future<void> _restoreAccount() async {
    if (accountBusy) return;
    if (mounted) setState(() => accountBusy = true);
    try {
      final user = await AccountApi.me(identityOnly: widget.initialArioMode);
      if (user != null && mounted) setState(() => accountUser = user);
    } catch (_) {
      // Offline use remains available; the saved account session is retried
      // the next time the app starts or the profile is opened.
    } finally {
      if (mounted) setState(() => accountBusy = false);
    }
  }

  void _applyAccountUser(Map<String, dynamic> user) {
    if (!mounted) return;
    // Only account identity and verified email are shared. Favorites, likes,
    // keyboard learning and Ario progress remain local to this installation.
    setState(() => accountUser = Map<String, dynamic>.from(user));
  }

  Future<void> _showAccountDialog({String? initialMode}) async {
    final identifier = TextEditingController();
    final email = TextEditingController(text: accountUser?['email']?.toString() ?? '');
    final code = TextEditingController();
    final displayName = TextEditingController();
    final username = TextEditingController();
    final password = TextEditingController();
    final currentPassword = TextEditingController();
    final newPassword = TextEditingController();
    var mode = initialMode ?? (accountUser == null ? 'login' : 'link');
    var sent = false;
    var busy = false;
    var message = '';
    var success = false;

    String authError(Map<String, dynamic> result, String fallback) {
      final raw = (result['error'] ?? result['message'] ?? '').toString().trim();
      final error = raw.toLowerCase().replaceAll('-', '_').replaceAll(' ', '_');
      if (raw.isNotEmpty && RegExp(r'[\u0600-\u06FF]').hasMatch(raw)) return raw;
      if (error.contains('invalid_credentials') || error.contains('invalid_password') || error.contains('invalid_username') || error.contains('wrong_password')) return 'نام کاربری یا گذرواژه نادرست است.';
      if (error.contains('otp_expired') || error.contains('code_expired')) return 'مهلت این کد به پایان رسیده است؛ کد تازه‌ای درخواست کنید.';
      if (error.contains('invalid_otp') || error.contains('otp_invalid') || error.contains('invalid_code') || error.contains('code_invalid')) return 'کد واردشده نادرست است.';
      if (error.contains('email_exists') || error.contains('email_already')) return 'این رایانامه از قبل به یک حساب متصل است.';
      if (error.contains('username_taken') || error.contains('username_exists')) return 'این نام کاربری قبلاً انتخاب شده است.';
      if (error.contains('rate_limit') || error.contains('too_many') || result['status'] == 429) return 'درخواست‌های زیادی فرستاده‌اید؛ کمی بعد دوباره تلاش کنید.';
      if (error.contains('unauthorized') || error.contains('session_expired')) return 'نشست شما معتبر نیست؛ دوباره وارد شوید.';
      if (error.contains('password_too_short') || error.contains('weak_password')) return 'گذرواژهٔ تازه باید دست‌کم ۸ نویسه داشته باشد.';
      switch (result['status']) {
        case 400:
        case 422: return fallback;
        case 401: return 'اطلاعات ورود یا کد تأیید معتبر نیست.';
        case 403: return 'این درخواست برای حساب شما مجاز نیست.';
        case 404: return 'حساب یا مسیر درخواستی پیدا نشد.';
        case 409: return 'این اطلاعات قبلاً در حساب دیگری ثبت شده است.';
        case 410: return 'مهلت این کد یا پیوند به پایان رسیده است.';
        case 429: return 'درخواست‌های زیادی فرستاده‌اید؛ کمی بعد دوباره تلاش کنید.';
        case 500:
        case 502:
        case 503: return 'سرویس حساب موقتاً دچار مشکل شده است؛ بعداً دوباره تلاش کنید.';
      }
      return fallback;
    }

    String requestFailure(Object error) {
      if (error is SocketException || error is TimeoutException || error is HandshakeException) return 'اتصال به سرویس حساب برقرار نشد؛ اینترنت را بررسی کنید و دوباره تلاش کنید.';
      if (error is FormatException) return 'پاسخ سرویس حساب قابل خواندن نیست؛ این مورد باید در سرور بررسی شود.';
      return 'درخواست انجام نشد؛ کمی بعد دوباره تلاش کنید.';
    }

    void showSessionPersistenceNotice(Map<String, dynamic> result) {
      if (result['sessionPersistenceFailed'] == true && mounted) {
        showTopBanner(
          context,
          title: 'ورود انجام شد',
          message: 'ذخیرهٔ امن نشست روی این دستگاه ناموفق بود؛ ممکن است پس از بستن برنامه دوباره به ورود نیاز داشته باشید.',
        );
      }
    }

    await showSpringBottomSheet<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> requestCode() async {
            final address = email.text.trim();
            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
              setDialogState(() { message = 'نشانی رایانامه را به‌درستی وارد کنید.'; success = false; });
              return;
            }
            setDialogState(() { busy = true; message = ''; });
            try {
              final purpose = mode == 'loginOtp' ? 'login' : mode == 'register' ? 'register' : mode == 'reset' ? 'reset' : 'link';
              final result = await AccountApi.requestOtp(email.text, purpose: purpose);
              if (!dialogContext.mounted) return;
              setDialogState(() {
                busy = false;
                sent = result['status'] == 200 && result['success'] == true;
                success = sent;
                message = sent
                    ? ((mode == 'loginOtp' || mode == 'reset')
                        ? 'اگر این رایانامه به حساب تأییدشده‌ای متصل باشد، کد ارسال می‌شود؛ صندوق ورودی و هرزنامه را بررسی کنید.'
                        : 'کد به رایانامه شما فرستاده شد؛ صندوق ورودی و هرزنامه را بررسی کنید.')
                    : (authError(result, 'ارسال کد انجام نشد.'));
              });
            } catch (error) {
              if (!dialogContext.mounted) return;
              setDialogState(() { busy = false; message = requestFailure(error); success = false; });
            }
          }

          Future<void> submit() async {
            setDialogState(() { busy = true; message = ''; });
            try {
              if (mode == 'loginOtp') {
                if (!sent || !RegExp(r'^\d{6}$').hasMatch(code.text.trim())) {
                  setDialogState(() { busy = false; message = 'کد شش‌رقمی را وارد کنید.'; success = false; });
                  return;
                }
                final result = await AccountApi.verifyOtp(email.text, code.text, purpose: 'login');
                final user = result['user'];
                if (result['status'] == 200 && user is Map) {
                  _applyAccountUser(Map<String, dynamic>.from(user));
                  showSessionPersistenceNotice(result);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } else if (dialogContext.mounted) {
                  setDialogState(() { busy = false; message = authError(result, 'ورود با کد انجام نشد.'); success = false; });
                }
                return;
              }

              if (mode == 'changePassword') {
                if (newPassword.text.length < 8) {
                  setDialogState(() { busy = false; message = 'گذرواژهٔ تازه باید دست‌کم ۸ نویسه باشد.'; success = false; });
                  return;
                }
                final result = await AccountApi.changePassword(
                  currentPassword: currentPassword.text,
                  newPassword: newPassword.text,
                );
                final user = result['user'];
                if (result['status'] == 200 && result['success'] == true && user is Map) {
                  _applyAccountUser(Map<String, dynamic>.from(user));
                  showSessionPersistenceNotice(result);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } else if (dialogContext.mounted) {
                  setDialogState(() { busy = false; message = authError(result, 'تغییر گذرواژه انجام نشد.'); success = false; });
                }
                return;
              }

              if (mode == 'login') {
                final result = await AccountApi.login(identifier: identifier.text, password: password.text);
                final user = result['user'];
                if ((result['status'] == 200) && user is Map) {
                  _applyAccountUser(Map<String, dynamic>.from(user));
                  showSessionPersistenceNotice(result);
                  if (result['passwordSetupRequired'] == true && mounted) {
                    showTopBanner(this.context, title: 'حساب ساخته شد', message: 'برای ورودهای بعدی از بازیابی گذرواژه، گذرواژه تعیین کنید.');
                  }
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } else if (dialogContext.mounted) {
                  setDialogState(() { busy = false; message = authError(result, 'نام کاربری یا گذرواژه نادرست است.'); success = false; });
                }
                return;
              }

              if (!sent || !RegExp(r'^\d{6}$').hasMatch(code.text.trim())) {
                setDialogState(() { busy = false; message = 'کد شش‌رقمی را وارد کنید.'; success = false; });
                return;
              }

              if (mode == 'register') {
                if (displayName.text.trim().isEmpty || username.text.trim().length < 3 || username.text.trim().length > 24) {
                  setDialogState(() { busy = false; message = 'نام نمایشی و نام کاربری معتبر را وارد کنید.'; success = false; });
                  return;
                }
                final verified = await AccountApi.verifyOtp(email.text, code.text, purpose: 'register');
                if (verified['status'] != 200 || verified['verificationToken'] is! String) {
                  if (dialogContext.mounted) setDialogState(() { busy = false; message = authError(verified, 'کد تأیید معتبر نیست.'); success = false; });
                  return;
                }
                final result = await AccountApi.register(
                  username: username.text,
                  displayName: displayName.text,
                  email: email.text,
                  emailVerificationToken: verified['verificationToken'] as String,
                );
                final user = result['user'];
                if ((result['status'] == 201 || result['status'] == 200) && user is Map) {
                  _applyAccountUser(Map<String, dynamic>.from(user));
                  showSessionPersistenceNotice(result);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } else if (dialogContext.mounted) {
                  setDialogState(() { busy = false; message = authError(result, 'ساخت حساب انجام نشد.'); success = false; });
                }
                return;
              }

              if (mode == 'link') {
                final result = await AccountApi.verifyOtp(email.text, code.text, purpose: 'link');
                final user = result['user'];
                if (result['status'] == 200 && user is Map) {
                  _applyAccountUser(Map<String, dynamic>.from(user));
                  showSessionPersistenceNotice(result);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } else if (dialogContext.mounted) {
                  setDialogState(() { busy = false; message = authError(result, 'تأیید رایانامه انجام نشد.'); success = false; });
                }
                return;
              }

              if (newPassword.text.length < 8) {
                setDialogState(() { busy = false; message = 'گذرواژهٔ تازه باید دست‌کم ۸ نویسه باشد.'; success = false; });
                return;
              }
              final verified = await AccountApi.verifyOtp(email.text, code.text, purpose: 'reset');
              if (verified['status'] != 200 || verified['passwordResetToken'] is! String) {
                if (dialogContext.mounted) setDialogState(() { busy = false; message = authError(verified, 'کد بازیابی معتبر نیست.'); success = false; });
                return;
              }
              final result = await AccountApi.resetPassword(
                email: email.text,
                passwordResetToken: verified['passwordResetToken'] as String,
                password: newPassword.text,
              );
              final resetUser = result['user'];
              if (result['status'] == 200 && result['success'] == true) {
                if (resetUser is Map) {
                  _applyAccountUser(Map<String, dynamic>.from(resetUser));
                  showSessionPersistenceNotice(result);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } else if (dialogContext.mounted) {
                  setDialogState(() {
                    busy = false;
                    success = true;
                    message = 'گذرواژه تغییر کرد؛ اکنون با گذرواژهٔ تازه وارد شوید.';
                    mode = 'login';
                    sent = false;
                    identifier.text = email.text;
                    password.clear();
                  });
                }
                return;
              }
              if (dialogContext.mounted) {
                setDialogState(() {
                  busy = false;
                  success = false;
                  message = authError(result, 'تغییر گذرواژه انجام نشد.');
                });
              }
            } catch (error) {
              if (!dialogContext.mounted) return;
              setDialogState(() { busy = false; message = requestFailure(error); success = false; });
            }
          }

          Widget field(TextEditingController controller, String label, {bool obscure = false, TextInputType? keyboard}) =>
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: TextField(
                  controller: controller,
                  obscureText: obscure,
                  keyboardType: keyboard,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: label,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(capR(48)),
                      borderSide: BorderSide(color: pal.div),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(capR(48)),
                      borderSide: BorderSide(color: pal.div),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(capR(48)),
                      borderSide: BorderSide(color: pal.sel, width: 1.5),
                    ),
                  ),
                ),
              );

          return AlertDialog(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(capR(56)),
            ),
            title: Text(
              mode == 'register' ? 'ساخت حساب سورن' : mode == 'link' ? 'اتصال رایانامه به حساب' : mode == 'reset' ? 'بازیابی گذرواژه' : mode == 'changePassword' ? 'تغییر گذرواژه' : mode == 'loginOtp' ? 'ورود با کد یک‌بارمصرف' : 'ورود به حساب سورن',
              style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800),
            ),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 360,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    mode == 'login'
                        ? 'با نام کاربری یا رایانامه و گذرواژه وارد شوید.'
                        : mode == 'loginOtp'
                            ? 'کد یک‌بارمصرف به رایانامه حساب شما فرستاده می‌شود.'
                            : mode == 'changePassword'
                                ? 'برای امنیت بیشتر، گذرواژهٔ فعلی و گذرواژهٔ تازه را وارد کنید.'
                                : mode == 'register'
                            ? 'برای ساخت حساب، رایانامه را تأیید کنید؛ هنگام ثبت‌نام گذرواژه لازم نیست.'
                            : mode == 'reset'
                                ? 'برای تغییر گذرواژه، کد تأیید به رایانامه حساب فرستاده می‌شود.'
                                : 'برای اتصال یا تغییر رایانامه حساب، کد را به نشانی تازه می‌فرستیم.',
                    style: TextStyle(color: pal.muted, height: 1.7, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  if (busy) ...[
                    const LinearProgressIndicator(minHeight: 2),
                    const SizedBox(height: 10),
                  ],
                  if (accountUser == null && (mode == 'login' || mode == 'loginOtp' || mode == 'register'))
                    Wrap(spacing: 8, children: [
                      ChoiceChip(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(capR(40)),
                        ),
                        label: const Text('ورود با گذرواژه'),
                        selected: mode == 'login',
                        onSelected: busy ? null : (_) => setDialogState(() { mode = 'login'; sent = false; message = ''; code.clear(); }),
                      ),
                      ChoiceChip(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(capR(40)),
                        ),
                        label: const Text('ورود با کد'),
                        selected: mode == 'loginOtp',
                        onSelected: busy ? null : (_) => setDialogState(() { mode = 'loginOtp'; sent = false; message = ''; code.clear(); }),
                      ),
                      ChoiceChip(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(capR(40)),
                        ),
                        label: const Text('ثبت‌نام'),
                        selected: mode == 'register',
                        onSelected: busy ? null : (_) => setDialogState(() { mode = 'register'; sent = false; message = ''; code.clear(); }),
                      ),
                    ]),
                  if (mode == 'login') ...[
                    field(identifier, 'نام کاربری یا رایانامه'),
                    field(password, 'گذرواژه', obscure: true),
                    Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: busy ? null : () => setDialogState(() { mode = 'reset'; sent = false; message = ''; }), child: const Text('گذرواژه را فراموش کرده‌اید؟'))),
                  ] else if (mode == 'loginOtp') ...[
                    field(email, 'نشانی رایانامه حساب', keyboard: TextInputType.emailAddress),
                    if (sent) field(code, 'کد شش‌رقمی رایانامه', keyboard: TextInputType.number),
                  ] else if (mode == 'changePassword') ...[
                    field(currentPassword, 'گذرواژهٔ فعلی', obscure: true),
                    field(newPassword, 'گذرواژهٔ تازه (حداقل ۸ نویسه)', obscure: true),
                  ] else if (mode == 'register') ...[
                    field(displayName, 'نام نمایشی'),
                    field(username, 'نام کاربری (۳ تا ۲۴ نویسه)'),
                    field(email, 'نشانی رایانامه', keyboard: TextInputType.emailAddress),
                    if (sent) field(code, 'کد شش‌رقمی رایانامه', keyboard: TextInputType.number),
                  ] else if (mode == 'link') ...[
                    field(email, 'نشانی رایانامه', keyboard: TextInputType.emailAddress),
                    if (sent) field(code, 'کد شش‌رقمی رایانامه', keyboard: TextInputType.number),
                  ] else ...[
                    field(email, 'نشانی رایانامه حساب', keyboard: TextInputType.emailAddress),
                    if (sent) ...[
                      field(code, 'کد شش‌رقمی بازیابی', keyboard: TextInputType.number),
                      field(newPassword, 'گذرواژهٔ تازه (دست‌کم ۸ نویسه)', obscure: true),
                    ],
                  ],
                  if (message.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(message, textAlign: TextAlign.center, style: TextStyle(color: success ? pal.sel : pal.accent, fontSize: 12.5, height: 1.6)),
                  ],
                ]),
              ),
            ),
            actions: [
              Pressable(
                child: TextButton(
                  style: TextButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(capR(40)),
                    ),
                  ),
                  onPressed: busy ? null : () => Navigator.pop(dialogContext),
                  child: const Text('بستن'),
                ),
              ),
              if (mode == 'login' || mode == 'changePassword')
                Pressable(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(capR(40)),
                      ),
                    ),
                    onPressed: busy ? null : submit,
                    child: Text(busy ? 'در حال بررسی…' : mode == 'changePassword' ? 'تغییر گذرواژه' : 'ورود'),
                  ),
                )
              else if (!sent)
                Pressable(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(capR(40)),
                      ),
                    ),
                    onPressed: busy ? null : requestCode,
                    child: Text(busy ? 'در حال ارسال…' : 'ارسال کد'),
                  ),
                )
              else
                Pressable(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(capR(40)),
                      ),
                    ),
                    onPressed: busy ? null : submit,
                    child: Text(busy ? 'در حال بررسی…' : mode == 'register' ? 'تأیید و ساخت حساب' : mode == 'link' ? 'تأیید و اتصال' : mode == 'loginOtp' ? 'تأیید و ورود' : 'تأیید و تغییر گذرواژه'),
                  ),
                ),
            ],
          );
        },
      ),
    );
    identifier.dispose();
    email.dispose();
    code.dispose();
    displayName.dispose();
    username.dispose();
    password.dispose();
    currentPassword.dispose();
    newPassword.dispose();
  }

  Future<void> _logoutAccount() async {
    if (accountBusy) return;
    setState(() => accountBusy = true);
    var serverLogoutFailed = false;
    try {
      await AccountApi.logout();
    } catch (_) {
      serverLogoutFailed = true;
    }
    if (!mounted) return;
    // Local credentials are cleared even offline; the server session may remain
    // valid until its own expiry if the logout request could not reach the Worker.
    setState(() { accountUser = null; accountBusy = false; });
    if (serverLogoutFailed) {
      showTopBanner(
        context,
        title: 'خروج انجام شد',
        message: 'ارتباط با سرور برقرار نشد و نشست سمت سرور ممکن است تا پایان اعتبارش فعال بماند.',
      );
    }
  }

  Future<void> _toggleFav(String word) async {
    setState(() {
      favorites.contains(word) ? favorites.remove(word) : favorites.add(word);
    });
    await SharedFiles.writeJson('favorites.json', {'words': favorites.toList()});
  }

  Future<void> _toggleLike(String word) async {
    setState(() {
      liked.contains(word) ? liked.remove(word) : liked.add(word);
    });
    await SharedFiles.writeJson('liked.json', {'words': liked.toList()});
  }

  void _go(int i) {
    if (tab == i) return;
    AppHaptics.selection();
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final d = dict;
    if (d == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final pages = arioMode
        ? <Widget>[_arioHome(d), _arioActivities(d), _arioWorkshop(d), _arioShop(), _arioProfile(d), _arioSettings()]
        : <Widget>[_home(d), _likedPage(d), _sectionsPage(d), _favoritesPage(d), _profilePage(d), _settingsPage(d)];
    return Scaffold(
      extendBody: true,
      body: SafeArea(
        top: true,
        bottom: false,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: Motion.base,
              switchInCurve: Motion.curve,
              switchOutCurve: Motion.snappy,
              transitionBuilder: enterTransition,
              child: KeyedSubtree(
                key: ValueKey('${tab}_${settings.direction}_${settings.textSize}'),
                child: pages[tab],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _searchFocused && !arioMode
          ? const SizedBox.shrink()
          : Container(
              color: Colors.transparent,
              child: _navBar(),
            ),
    );
  }

  /// Original v0.4.1 navigation structure: the active item expands,
  /// its label is revealed, and one capsule slides behind the active item.
  /// The surface is solid; the measured capsule is clipped to the nav row
  /// to prevent the lower-edge paint protrusion from the previous version.
  void _measureIndicator() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final stackBox =
          _navStackKey.currentContext?.findRenderObject() as RenderBox?;
      final tabBox =
          _tabKeys[tab].currentContext?.findRenderObject() as RenderBox?;
      if (stackBox == null || tabBox == null || !stackBox.hasSize || !tabBox.hasSize) {
        return;
      }
      final pos = tabBox.localToGlobal(Offset.zero, ancestor: stackBox);
      // A one-logical-pixel inset keeps antialiased edges inside the measured
      // tab bounds and prevents the indicator from hanging below the capsule.
      final left = (pos.dx + 1).clamp(0.0, stackBox.size.width).toDouble();
      final right = (pos.dx + tabBox.size.width - 1)
          .clamp(left, stackBox.size.width)
          .toDouble();
      final width = right - left;
      if ((left - _indLeft).abs() > .5 ||
          (width - _indWidth).abs() > .5) {
        setState(() {
          _indLeft = left;
          _indWidth = width;
        });
      }
    });
  }

  Widget _navBar() {
    final items = arioMode
        ? <(IconData, String)>[
            (Symbols.home_rounded, 'پیشگاه'),
            (Symbols.event_note_rounded, 'فعالیت‌ها'),
            (Symbols.science_rounded, 'کارگاه'),
            (LucideIcons.shoppingCart, 'فروشگاه'),
            (Symbols.person_rounded, 'نمایه'),
            (Symbols.settings_rounded, 'پیکربندی'),
          ]
        : <(IconData, String)>[
            (Symbols.home_rounded, 'پیشگاه'),
            (Symbols.favorite_rounded, 'پسندیده‌ها'),
            (Symbols.grid_view_rounded, 'بخش‌ها'),
            (Symbols.bookmark_rounded, 'نشان‌شده'),
            (Symbols.person_rounded, 'نمایه'),
            (Symbols.settings_rounded, 'پیکربندی'),
          ];

    Widget navItem(int i) => GestureDetector(
      key: _tabKeys[i],
      behavior: HitTestBehavior.opaque,
      onTap: () => _go(i),
      child: AnimatedContainer(
        duration: Motion.base,
        curve: Motion.curve,
        padding: EdgeInsets.symmetric(
          horizontal: tab == i ? 17 : 12,
          vertical: 14,
        ),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(capR(45)),
        ),
        child: AnimatedSize(
          duration: Motion.base,
          curve: Motion.curve,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: Motion.fast,
                switchInCurve: Motion.curve,
                switchOutCurve: Motion.curve,
                transitionBuilder: (child, anim) => SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero)
                      .animate(CurvedAnimation(parent: anim, curve: Motion.snappy)),
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.82, end: 1).animate(CurvedAnimation(parent: anim, curve: Motion.snappy)),
                    child: child,
                  ),
                ),
                child: Icon(
                  key: ValueKey<bool>(tab == i),
                  items[i].$1,
                  size: 23,
                  fill: tab == i ? 1 : 0,
                  weight: tab == i ? 600 : 400,
                  color: tab == i
                      ? pal.bg
                      : pal.ink.withValues(alpha: .72),
                ),
              ),
              if (tab == i)
                TweenAnimationBuilder<Offset>(
                  tween: Tween(begin: const Offset(0, 0.16), end: Offset.zero),
                  duration: Motion.base,
                  curve: Motion.curve,
                  builder: (_, offset, child) => FractionalTranslation(translation: offset, child: child),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: 7),
                      Text(
                        items[i].$2,
                        style: TextStyle(
                          color: pal.bg,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    _measureIndicator();
    final selSoft = Color.lerp(pal.sel, pal.bg, 0.38)!;
    return Container(
      margin: const EdgeInsets.fromLTRB(22, 6, 22, 14),
      child: LiquidGlass(
        radius: capR(63),
        refraction: 3.2,
        tint: pal.cardC.withValues(alpha: 0.12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: pal.cardC.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(capR(63)),
            border: Border.all(color: pal.div.withValues(alpha: 0.6)),
          ),
          child: Stack(
            key: _navStackKey,
            clipBehavior: Clip.hardEdge,
            children: [
              AnimatedPositioned(
                duration: Motion.base,
                curve: Motion.curve,
                left: _indLeft,
                top: 0,
                bottom: 0,
                width: _indWidth,
                child: Center(
                  child: SizedBox(
                    height: 44,
                    width: double.infinity,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(capR(42)),
                      child: ColoredBox(color: selSoft),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  // Edge actions stay anchored; only the middle four redistribute.
                  navItem(0),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: arioMode
                          ? [navItem(1), navItem(2), navItem(3), navItem(4)]
                          : [navItem(1), navItem(2), navItem(3), navItem(4)],
                    ),
                  ),
                  navItem(5),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Learning hub ----------
  void _openHomeCollection(Dictionary d, int collection) {
    _searchFocus.unfocus();
    setState(() {
      _homeCollection = collection;
      query = '';
      _searchCtl.clear();
      _homePoems = null;
      if (collection == 2) _homePoets = _loadHomePoets();
      if (collection == 3) _homeBooks = GanjoorData.bookCatalog();
    });
    _open(_homeCollectionPage(d));
  }

  Widget _home(Dictionary d) {
    final sections = <(IconData, String, String, int?)>[
      (LucideIcons.fileText, 'واژه‌ها', 'دیکشنری عربی به فارسی', 0),
      (LucideIcons.fileText, 'پندواژه‌ها', 'ضرب‌المثل‌ها و پندهای فارسی', 1),
      (LucideIcons.users, 'شاعران', 'زندگی و آثار شاعران', 2),
      (LucideIcons.archive, 'کتاب‌ها', 'کتابخانهٔ آثار ادبی', 3),
      (LucideIcons.pencil, 'شعرها', 'جست‌وجو و خواندن شعر', 4),
      (LucideIcons.grid3x3, 'دسته‌بندی واژگان', 'واژه‌ها بر پایهٔ زمینه و موضوع', null),
      (LucideIcons.type, 'ابزارهای زبان', 'درست‌نویسی، ریشه‌شناسی و ابزارها', null),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, kNavClearance),
      child: Column(
        children: [
          const SizedBox(height: 8),
          const SourenLogo(width: 116, animate: false),
          const SizedBox(height: 28),
          Pressable(
            onTap: () => _openHomeCollection(d, 0),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
              decoration: BoxDecoration(
                color: pal.cardC,
                borderRadius: BorderRadius.circular(capR(58)),
              ),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  Icon(LucideIcons.search, color: pal.accent, size: 21),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'جست‌وجو در گنجینه‌ها',
                      style: TextStyle(color: pal.muted, fontSize: 14.5),
                    ),
                  ),
                  Icon(LucideIcons.arrowLeft, color: pal.muted, size: 18),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'گنجینه‌ها و بخش‌ها',
              style: TextStyle(color: pal.ink, fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.only(bottom: 8),
              itemCount: sections.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.48,
              ),
              itemBuilder: (context, index) {
                final section = sections[index];
                return Enter(
                  index: index,
                  child: Pressable(
                    onTap: () {
                      final collection = section.$4;
                      if (collection != null) {
                        _openHomeCollection(d, collection);
                      } else if (index == 5) {
                        _open(_categoriesPage(d));
                      } else {
                        _go(2);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                      decoration: BoxDecoration(
                        color: pal.pillC,
                        borderRadius: BorderRadius.circular(capR(52)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Padding(
                              // Keep the list just a little shorter than the action column;
                              // in search mode let it use the full screen height.
                              padding: EdgeInsets.only(bottom: _searchFocused ? 0 : 5),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _homeCollectionHeader(),
                                  const SizedBox(height: 6),
                                  Expanded(
                                    child: AnimatedSwitcher(
                                    duration: Motion.slow,
                                    switchInCurve: Motion.curve,
                                    switchOutCurve: Motion.snappy,
                                    transitionBuilder: enterTransition,
                                    child: KeyedSubtree(
                                      key: ValueKey('home-$_homeCollection-$_searchFocused'),
                                      child: _homeCollectionView(d, results),
                                    ),
                                  ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            section.$3,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: pal.muted, fontSize: 10.5, height: 1.45),
                          ),
                          AnimatedContainer(
                            duration: Motion.slow,
                            curve: Motion.spring,
                            width: _searchFocused ? 0 : 124,
                            child: ClipRect(
                                child: AnimatedSlide(
                                  offset: _searchFocused ? const Offset(-0.22, 0) : Offset.zero,
                                  duration: Motion.slow,
                                  curve: Motion.interactive,
                                  child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.topCenter,
                                  child: SizedBox(
                                    width: 124,
                                    child: Column(
                                      children: [
                                        _sidePill(
                                          'گنجینهٔ واژه‌ها',
                                          () => _open(
                                            LexiconPage(
                                              dict: d,
                                              onTapEntry: _showEntry,
                                            ),
                                          ),
                                        ),
                                        _sidePill(
                                          'درست‌نویسی',
                                          () => _open(CorrectorPage(dict: d)),
                                        ),
                                        _sidePill(
                                          'پندواژه',
                                          () => _open(_pandvazhePage(d)),
                                        ),
                                        _sidePill(
                                          'واژه‌های تازه',
                                          () => _open(_freshPage(d)),
                                        ),
                                        _sidePill(
                                          'واژهٔ روز',
                                          () => _pushPage(_dailyPage(d)),
                                        ),
                                        _sidePill(
                                          'کتابخانهٔ شعر',
                                          () => _open(_ganjoorPage(d)),
                                        ),
                                        _sidePill(
                                          'ریشه‌شناسی',
                                          () => _open(EtymologyPage(
                                            dict: d,
                                            liked: liked,
                                            favorites: favorites,
                                            onToggleLike: _toggleLike,
                                            onToggleBookmark: _toggleFav,
                                          )),
                                        ),
                                        const SizedBox(height: 4),
                                        SizedBox(
                                          height: 118,
                                          child: _homeMetrics(d),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: logoBottom,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: SourenLogo(
                      width: 112,
                      animate: false,
                      color: pal.sel,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: searchTop,
                left: 0,
                right: 0,
                child: _searchCapsule(),
              ),
              Positioned(
                top: 20,
                right: 0,
                child: AnimatedSwitcher(
                  duration: Motion.fast,
                  transitionBuilder: (child, anim) => SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0.24, 0), end: Offset.zero)
                        .animate(CurvedAnimation(parent: anim, curve: Motion.snappy)),
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.86, end: 1).animate(CurvedAnimation(parent: anim, curve: Motion.snappy)),
                      child: child,
                    ),
                  ),
                  child: _searchFocused
                      ? IconButton(
                          key: const ValueKey('back'),
                          icon: Icon(
                            LucideIcons.arrowLeft,
                            color: pal.ink,
                            size: 24,
                          ),
                          onPressed: () => _searchFocus.unfocus(),
                        )
                      : const SizedBox.shrink(key: ValueKey('none')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _homeCollectionPage(Dictionary d) {
    final wordResults = d.entries.where((entry) {
      if (!entry.hasFa) return false;
      return query.isEmpty ||
          entry.ar.contains(query) ||
          entry.fa.any((meaning) => meaning.contains(query));
    }).toList(growable: false);
    return _pageShell(
      'کاوش در گنجینه‌ها',
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
        child: Column(
          children: [
            _homeCollectionHeader(),
            const SizedBox(height: 8),
            _searchCapsule(),
            const SizedBox(height: 8),
            Expanded(child: _homeCollectionView(d, wordResults)),
          ],
        ),
      ),
      back: true,
    );
  }

  Widget _homeCollectionHeader() {
    const labels = [
      'گنجینۀ واژه‌ها',
      'گنجینۀ پندواژه‌ها',
      'گنجینۀ شاعران',
      'گنجینۀ کتاب‌ها',
      'گنجینۀ شعرها',
    ];
    const icons = <IconData>[
      Symbols.translate_rounded,
      Symbols.format_quote_rounded,
      Symbols.person_rounded,
      Symbols.menu_book_rounded,
      Symbols.format_quote_rounded,
    ];
    return Pressable(
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        sheetAnimationStyle: const AnimationStyle(
          curve: Motion.bouncy,
          reverseCurve: Motion.snappy,
          duration: Motion.slow,
          reverseDuration: Motion.base,
        ),
        builder: (sheetContext) => PopupSheetFrame(child: (LiquidGlass(
          radius: capR(56),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Pressable(
                      onTap: () {
                        setState(() {
                          _homeCollection = i;
                          if (i == 2) {
                            _homePoets = _loadHomePoets();
                          } else if (i == 3) {
                            _homeBooks = GanjoorData.bookCatalog();
                          }
                        });
                        Navigator.of(sheetContext).pop();
                      },
                      child: Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(minHeight: 52),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: i == _homeCollection ? pal.pillC : Colors.transparent,
                          borderRadius: BorderRadius.circular(capR(52)),
                        ),
                        child: Row(
                          textDirection: TextDirection.rtl,
                          children: [
                            Icon(icons[i], size: 20, color: i == _homeCollection ? pal.sel : pal.muted),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                labels[i],
                                textDirection: TextDirection.rtl,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: i == _homeCollection ? pal.ink : pal.muted,
                                  fontSize: 14,
                                  fontWeight: i == _homeCollection ? FontWeight.w800 : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (i == _homeCollection) ...[
                              const SizedBox(width: 8),
                              Icon(Symbols.check_rounded, size: 18, color: pal.sel),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ))),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            Expanded(
              child: Text(
                labels[_homeCollection.clamp(0, labels.length - 1).toInt()],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                style: TextStyle(color: pal.ink, fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 10),
            Icon(Symbols.expand_more_rounded, size: 20, color: pal.muted),
          ],
        ),
      ),
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _loadHomePoets() async {
    final manifest = await GanjoorData.json('manifest.json');
    return GanjoorData.rows(manifest['Poets'] ?? manifest['poets']);
  }

  Widget _homeEntityList(
    Future<List<Map<String, dynamic>>> future, {
    required bool poets,
  }) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ganjoorError(
            'بارگذاری این گنجینه انجام نشد.',
            () => setState(() {
              if (poets) {
                _homePoets = _loadHomePoets();
              } else {
                _homeBooks = GanjoorData.bookCatalog();
              }
            }),
          );
        }
        final rows = (snapshot.data ?? const <Map<String, dynamic>>[])
            .where((row) {
          final title = (row['Nickname'] ?? row['Title'] ?? row['Name'] ??
                  row['nickname'] ?? row['title'] ?? row['name'] ?? '')
              .toString();
          final subtitle = (row['Name'] ?? row['PoetName'] ??
                  row['PoetNickname'] ?? row['name'] ?? '')
              .toString();
          return query.isEmpty || title.contains(query) || subtitle.contains(query);
        }).toList(growable: false);
        if (rows.isEmpty) {
          return Center(
            child: Text(
              poets ? 'شاعری پیدا نشد' : 'کتابی پیدا نشد',
              style: TextStyle(color: pal.muted),
            ),
          );
        }
        return edgeFade(
          fadeExtent: 0.17,
          fadeStrength: 1.0,
          child: ListView.separated(
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            itemCount: rows.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: pal.div),
            itemBuilder: (_, i) {
              final row = rows[i];
              String value(List<String> keys) {
                for (final key in keys) {
                  final v = row[key];
                  if (v != null && v.toString().trim().isNotEmpty) {
                    return v.toString();
                  }
                }
                return '';
              }
              final title = value(
                poets
                    ? ['Nickname', 'nickname', 'Name', 'name']
                    : ['Title', 'title', 'Name', 'name'],
              );
              final subtitle = value(
                poets
                    ? ['Name', 'name']
                    : ['PoetName', 'PoetNickname', 'poetName'],
              );
              final full = value(['FullUrl', 'fullUrl', 'Url', 'url'])
                  .replaceFirst(RegExp(r'^/'), '');
              return ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(
                  poets ? LucideIcons.user : LucideIcons.notebookPen,
                  color: pal.sel,
                ),
                title: Text(
                  title.isEmpty ? (poets ? 'شاعر' : 'کتاب') : title,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  subtitle,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(color: pal.muted, fontSize: 11.5),
                ),
                trailing: Icon(LucideIcons.chevronLeft, size: 17, color: pal.muted),
                onTap: full.isEmpty
                    ? null
                    : () => _open(GanjoorNodePage(
                          title: title,
                          path: full,
                          depth: poets ? 0 : 1,
                          dictionary: dict,
                          liked: liked,
                          favorites: favorites,
                          onToggleLike: _toggleLike,
                          onToggleBookmark: _toggleFav,
                          onOpenEntry: _showEntry,
                        )),
              );
            },
          ),
        );
      },
    );
  }

  Widget _homeCollectionView(Dictionary d, List<Entry> wordResults) {
    if (_homeCollection == 0) {
      return _pairList(
        wordResults,
        bottomPad: 0,
        singleLine: true,
      );
    }
    if (_homeCollection == 1) {
      final rows = proverbs.where((item) =>
        query.isEmpty || item.$1.contains(query) || item.$2.contains(query)
      ).toList();
      if (rows.isEmpty) {
        return Center(
          child: Text('پندواژه‌ای پیدا نشد', style: TextStyle(color: pal.muted)),
        );
      }
      return edgeFade(
        fadeExtent: 0.17,
        fadeStrength: 1.0,
        child: ListView.separated(
          padding: const EdgeInsets.only(top: 4, bottom: 12),
          itemCount: rows.length,
          separatorBuilder: (_, __) => Divider(height: 1, color: pal.div),
          itemBuilder: (_, i) => InkWell(
            onTap: () => _showProverb(rows[i].$1, rows[i].$2),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(rows[i].$1,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 4),
                  Text(rows[i].$2,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: pal.muted, fontSize: 12.5)),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (_homeCollection == 2) {
      return _homeEntityList(_homePoets ??= _loadHomePoets(), poets: true);
    }
    if (_homeCollection == 3) {
      return _homeEntityList(_homeBooks ??= GanjoorData.bookCatalog(), poets: false);
    }
    final future = _homePoems ??= query.isEmpty
        ? GanjoorData.searchPoemsForTerms(['\u0639\u0634\u0642', '\u062f\u0644', '\u0632\u0646\u062f\u06af\u06cc'])
        : GanjoorData.searchPoems(query);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final poems = snapshot.data ?? const <Map<String, dynamic>>[];
        if (poems.isEmpty) {
          return Center(
            child: Text('شعری پیدا نشد', style: TextStyle(color: pal.muted)),
          );
        }
        return edgeFade(
                    fadeExtent: 0.17,
          fadeStrength: 0.94,
          child: ListView.separated(
            padding: const EdgeInsets.only(top: 4, bottom: 12),
            itemCount: poems.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: pal.div),
            itemBuilder: (_, i) {
              final poem = poems[i];
              String value(List<String> keys) {
                for (final key in keys) {
                  final v = poem[key];
                  if (v != null && v.toString().trim().isNotEmpty) return v.toString();
                }
                return '';
              }
              final title = value(['Title', 'title']).isEmpty ? 'شعر' : value(['Title', 'title']);
              final poet = value(['PoetName', 'PoetNickname', 'poetName']);
              final fullTitle = value(['FullTitle', 'fullTitle']);
              final full = value(['FullUrl', 'fullUrl', 'Url', 'url']).replaceFirst(RegExp(r'^/'), '');
              return ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(title, textAlign: TextAlign.right,
                    style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700)),
                subtitle: fullTitle.isEmpty
                    ? Text(poet, textAlign: TextAlign.right,
                        style: TextStyle(color: pal.muted, fontSize: 11.5))
                    : _ganjoorBreadcrumb(
                        context,
                        fullTitle: fullTitle,
                        path: 'poets/$full.json',
                        dictionary: d,
                        liked: liked,
                        favorites: favorites,
                        onToggleLike: _toggleLike,
                        onToggleBookmark: _toggleFav,
                        onOpenEntry: _showEntry,
                      ),
                trailing: Icon(LucideIcons.chevronLeft, size: 17, color: pal.muted),
                onTap: full.isEmpty ? null : () => _open(GanjoorPoemPage(
                  title: title,
                  path: 'poets/$full.json',
                  dictionary: d,
                  liked: liked,
                  favorites: favorites,
                  onToggleLike: _toggleLike,
                  onToggleBookmark: _toggleFav,
                  onOpenEntry: _showEntry,
                )),
              );
            },
          ),
        );
      },
    );
  }

  Widget _searchCapsule() {
    return SizedBox(
      height: 58,
      child: LiquidGlass(
        radius: capR(58),
        refraction: 2.5,
        tint: pal.cardC.withValues(alpha: 0.12),
        child: TextField(
          scrollPadding: EdgeInsets.zero,
          controller: _searchCtl,
        focusNode: _searchFocus,
        onChanged: (v) => setState(() {
          query = v.trim();
          _homePoems = null;
        }),
        decoration: InputDecoration(
          hintText: const [
            'واژه‌ای را جستجو کنید',
            'پندواژه‌ای را جستجو کنید',
            'نام شاعری را جستجو کنید',
            'نام کتابی را جستجو کنید',
            'عنوان شعر یا نام شاعر را جستجو کنید',
          ][_homeCollection.clamp(0, 4).toInt()],
          hintStyle: TextStyle(color: pal.muted, fontSize: 14.5),
          prefixIcon: Transform.translate(
            offset: const Offset(-4, 0),
            child: Icon(LucideIcons.search, color: pal.muted, size: 20),
          ),
          filled: false,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 18),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(capR(58)),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(capR(58)),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(capR(58)),
            borderSide: BorderSide.none,
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(capR(58)),
            borderSide: BorderSide.none,
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(capR(58)),
            borderSide: BorderSide.none,
          ),
          ),
        ),
      ),
    );
  }

  Widget _homeMetrics(Dictionary d) {
    return SizedBox(
      width: 124,
      child: FutureBuilder<Map<String, int>>(
        future: GanjoorData.stats(),
        builder: (context, snapshot) {
          // Show the last published corpus totals while remote stats load.
          // Never flash a misleading zero for the poem count.
          final stats = snapshot.data ?? GanjoorData.fallbackStats;
          final values = <(String, int)>[
            ('واژه', d.entries.length),
            ('برابر', d.pairCount),
            ('پندواژه', proverbs.length),
            ('شاعر', stats['poets'] ?? 0),
            ('کتاب', stats['books'] ?? 0),
            ('شعر', stats['poems'] ?? 0),
            ('شخص', stats['people'] ?? 0),
            ('مکان', stats['locations'] ?? 0),
            ('آرایه', stats['literaryDevices'] ?? 0),
            ('مفهوم', stats['literaryConcepts'] ?? 0),
            ('برچسب ادبی', stats['literaryTags'] ?? 0),
            ('ریشه', PersianRoots.index(d).length),
            ('دسته', catOrder.length),
          ];
          final selected = _metricIndex % values.length;
          final item = values[selected];
          void step(int delta) => setState(() {
            _metricIndex =
                (_metricIndex + delta + values.length) % values.length;
          });
          return Pressable(
            onTap: () => step(1),
            child: GestureDetector(
              onHorizontalDragStart: (_) => _metricDrag.stop(),
              onHorizontalDragUpdate: (details) {
                _metricDrag.value = (_metricDrag.value + details.delta.dx)
                    .clamp(-120.0, 120.0).toDouble();
              },
              onHorizontalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                final drag = _metricDrag.value;
                if (velocity.abs() >= 80 || drag.abs() >= 36) {
                  step((velocity.abs() >= 80 ? velocity : drag) < 0 ? -1 : 1);
                }
                _metricDrag.animateWith(SpringSimulation(
                  const SpringDescription(mass: 1, stiffness: 157.9, damping: 25.1),
                  _metricDrag.value, 0, velocity,
                ));
              },
              onHorizontalDragCancel: () => _metricDrag.animateWith(SpringSimulation(
                const SpringDescription(mass: 1, stiffness: 157.9, damping: 25.1),
                _metricDrag.value, 0, 0,
              )),
              child: Transform.translate(
                offset: Offset(_metricDrag.value, 0),
                child: Container(
                width: double.infinity,
                height: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: pal.cardC,
                  borderRadius: BorderRadius.circular(capR(68)),
                ),
                child: Column(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: Motion.base,
                          switchInCurve: Motion.curve,
                          switchOutCurve: Motion.snappy,
                          transitionBuilder: (child, animation) => SlideTransition(
                            position: Tween<Offset>(begin: const Offset(0, 0.16), end: Offset.zero)
                                .animate(CurvedAnimation(parent: animation, curve: Motion.bouncy)),
                            child: ScaleTransition(
                              scale: Tween<double>(begin: 0.92, end: 1).animate(
                                CurvedAnimation(parent: animation, curve: Motion.bouncy),
                              ),
                              child: child,
                            ),
                          ),
                          child: FittedBox(
                            key: ValueKey(item.$2),
                            fit: BoxFit.scaleDown,
                            child: Text(
                              faNum(item.$2),
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                color: pal.ink,
                                fontSize: 27,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          textDirection: TextDirection.rtl,
                          children: [
                            Flexible(
                              child: Text(
                                item.$1,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: pal.muted,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var i = 0; i < values.length; i++)
                                  AnimatedContainer(
                                    duration: Motion.base,
                                    curve: Motion.spring,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 1.5,
                                    ),
                                    width: i == selected ? 8 : 3,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: i == selected
                                          ? pal.sel
                                          : pal.faint.withValues(alpha: .55),
                                      borderRadius: BorderRadius.circular(capR(9)),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              )),
            ),
          );
        },
      ),
    );
  }

  Widget _sidePill(
    String label,
    VoidCallback onTap, {
    bool compact = false,
  }) {
    final height = compact ? 29.0 : 51.0;
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 0 : 11),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Pressable(
          onTap: onTap,
          child: LayoutBuilder(
            builder: (context, constraints) => Container(
              width: double.infinity,
              height: constraints.maxHeight,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: pal.pillC,
                borderRadius: BorderRadius.circular(
                  capR(constraints.maxHeight),
                ),
              ),
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: pal.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Word list with fades physically anchored to the top and bottom
  /// edges of its own visible viewport, below the collection header.
  /// [bottomPad] clears the floating nav bar on tab pages.
  /// [singleLine] (home): word right-aligned, meaning left-aligned.
  Widget _pairList(
    List<Entry> items, {
    double bottomPad = 0,
    bool singleLine = false,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Text('واژه‌ای پیدا نشد', style: TextStyle(color: pal.muted)),
      );
    }
    return edgeFade(
            fadeExtent: 0.17,
      fadeStrength: 0.94,
      child: ListView.separated(
        padding: EdgeInsets.only(top: 6, bottom: bottomPad),
        itemCount: items.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: pal.div),
        itemBuilder: (_, i) => _pairRow(items[i], singleLine: singleLine),
      ),
    );
  }

  /// Large, bold Arabic headword with a smaller, lighter Persian equivalent.
  Widget _pairRow(Entry e, {bool singleLine = false}) {
    final wordStyle = TextStyle(
      fontWeight: FontWeight.w700,
      fontSize: 17.5,
      color: pal.ink,
    );
    final meaningStyle = TextStyle(
      color: e.hasFa ? pal.muted : pal.faint,
      fontSize: 13.5,
    );
    final actions = LikeBookmarkButtons(
      liked: liked.contains(e.ar),
      bookmarked: favorites.contains(e.ar),
      onToggleLike: () => _toggleLike(e.ar),
      onToggleBookmark: () => _toggleFav(e.ar),
    );
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: singleLine
            ? [
                Expanded(
                  flex: 5,
                  child: Text(
                    e.ar,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: wordStyle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 6,
                  child: Text(
                    meaningText(e, single: true),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.left,
                    style: meaningStyle,
                  ),
                ),
              ]
            : [
                Text(e.ar, style: wordStyle),
                ArioWordAudioButton(wordId: e.ar, enabled: settings.soundEnabled, color: pal.sel, size: 18),
                const SizedBox(width: 12),
                Expanded(child: Text(meaningText(e), style: meaningStyle)),
                actions,
              ],
      ),
    );
    return Hero(
      tag: 'entry:${e.ar}',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: () => _showEntry(e), child: row),
      ),
    );
  }

  void _open(Widget page) {
    // Shell-built pages (_pageShell / _arioPageShell) are intentionally
    // content-only widgets. A pushed route needs its own Material/Scaffold
    // surface so it inherits the app font, text defaults and warm background.
    // Pages that already own a Scaffold (for example Ganjoor pages) stay intact.
    final routePage = page is Directionality
        ? Scaffold(
            backgroundColor: pal.bg,
            body: SafeArea(child: page),
          )
        : page;
    Navigator.of(context).push(_softRoute(routePage));
  }

  /// Proverb page wired to the shell's like/favorite storage.
  Widget _pandvazhePage(Dictionary d) => PandvazhePage(
    proverbs: proverbs,
    dict: d,
    onOpenEntry: _showEntry,
    liked: liked,
    favorites: favorites,
    onToggleLike: _toggleLike,
    onToggleFav: _toggleFav,
  );

  /// Fresh-words page (new words of the latest update) + Word of the Day.
  Widget _freshPage(Dictionary d) =>
      FreshPage(dict: d, onWordOfDay: () => _pushPage(_dailyPage(d)));

  /// Pushes a shell-built page (pageShell column) as its own route.
  void _pushPage(Widget body) {
    Navigator.of(context).push(
      _softRoute(Scaffold(body: SafeArea(child: body))),
    );
  }

  /// Word detail card (round 3): the shared DetailSheet — the same
  /// card as a proverb's. Like/bookmark update in place; the sheet is
  /// never closed and re-opened (that was the "another card opens"
  /// bug: the old handlers did Navigator.pop + _showEntry again).
  void _showProverb(String title, String meaning) {
    final key = 'proverb:$title';
    final card = ShareCardData(
      title: title,
      lines: [meaning],
      caption: 'پندواژه فارسی',
    );
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: const AnimationStyle(
        curve: Motion.bouncy,
        reverseCurve: Motion.snappy,
        duration: Motion.slow,
        reverseDuration: Motion.base,
      ),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(capR(58))),
      ),
      builder: (sheetContext) => PopupSheetFrame(child: (LiquidGlass(
        radius: capR(56),
        tint: pal.cardC.withValues(alpha: 0.12),
        child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * .92,
        ),
        child: SingleChildScrollView(
          child: DetailSheet(
            card: card,
          initialLiked: liked.contains(key) || liked.contains(title),
          initialBookmarked: favorites.contains(key) || favorites.contains(title),
          onToggleLike: () => _toggleLike(key),
            onToggleBookmark: () => _toggleFav(key),
          ),
        ),
      )
      ))),
    );
  }

  void _showRootPopup(String word) {
    final current = dict;
    if (current == null || word.trim().isEmpty) return;
    final key = 'root:$word';
    final rows = PersianRoots.index(current);
    final base = PersianRoots.baseOf(word);
    final related = PersianRoots.sameBase(rows, word);
    final lines = <String>[
      'بن‌واژه: $base',
      if (related.isNotEmpty)
        'واژه‌های هم‌بن: ${related.map((item) => item.word).join('، ')}',
      'این بن‌واژه از ساخت صرفی واژه به‌دست آمده و لزوماً خاستگاه تاریخی آن نیست.',
    ];
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: const AnimationStyle(
        curve: Motion.bouncy,
        reverseCurve: Motion.snappy,
        duration: Motion.slow,
        reverseDuration: Motion.base,
      ),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(capR(62))),
      ),
      builder: (sheetContext) => PopupSheetFrame(child: (LiquidGlass(
        radius: capR(56),
        tint: pal.cardC.withValues(alpha: 0.12),
        child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * .92,
        ),
        child: SingleChildScrollView(
          child: DetailSheet(
            card: ShareCardData(
              title: word,
              lines: lines,
              caption: 'ریشه‌شناسی فارسی · بن‌واژهٔ ساختاری',
            ),
            initialLiked: liked.contains(key),
            initialBookmarked: favorites.contains(key),
            onToggleLike: () => _toggleLike(key),
            onToggleBookmark: () => _toggleFav(key),
          ),
        ),
      )
      ))),
    );
  }

  void _showEntry(Entry e) {
    final catId = categories.categoryOf(e.ar);
    final card = ShareCardData(
      title: e.ar,
      lines: [
        e.hasFa
            ? 'برابر فارسی: ${e.fa.join('، ')}'
            : 'برای این واژه هنوز برابر فارسی ثبت نشده است.',
        if (e.concept.isNotEmpty) 'شرح: ${e.concept}',
      ],
      caption: catId == null ? null : 'دسته: ${catMeta[catId]?.$2 ?? catId}',
    );
    showModalBottomSheet(
      context: context,
      sheetAnimationStyle: const AnimationStyle(
        curve: Motion.bouncy,
        reverseCurve: Motion.snappy,
        duration: Motion.slow,
        reverseDuration: Motion.base,
      ),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(capR(58))),
      ),
      builder: (sheetContext) => PopupSheetFrame(child: (LiquidGlass(
        radius: capR(56),
        tint: pal.cardC.withValues(alpha: 0.12),
        child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * .92,
        ),
        child: SingleChildScrollView(
          child: Hero(
            tag: 'entry:${e.ar}',
            child: Material(
              type: MaterialType.transparency,
              child: DetailSheet(
                card: card,
        initialLiked: liked.contains(e.ar),
        initialBookmarked: favorites.contains(e.ar),
        onToggleLike: () => _toggleLike(e.ar),
        onToggleBookmark: () => _toggleFav(e.ar),
        etymologyWord: e.hasFa ? e.fa.first : null,
        relatedPersianWords: e.fa,
        onOpenEtymology: () {
          Navigator.of(context).pop();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && e.hasFa) {
              _showRootPopup(e.fa.first);
            }
          });
        },
              ),
            ),
          ),
        ),
      )
      ))),
    );
  }

  Widget _savedFilterBar({
    required int selected,
    required ValueChanged<int> onChanged,
  }) {
    const labels = ['واژه', 'پندواژه', 'شعر', 'کتاب', 'ریشه‌شناسی'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Pressable(
              onTap: () => onChanged(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected == i
                        ? pal.ink
                        : pal.muted.withValues(alpha: 0.62),
                    fontSize: 11.5,
                    fontWeight: selected == i
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _savedFilterContent(int index, Widget content) => Transform.translate(
    offset: Offset(_savedFilterDrag.value, 0),
    child: AnimatedSwitcher(
      duration: Motion.base,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.snappy,
      transitionBuilder: (child, animation) => _SwipePageTransition(
        animation: animation,
        direction: _savedFilterDirection,
        child: child,
      ),
      child: KeyedSubtree(key: ValueKey<int>(index), child: content),
    ),
  );

  void _beginSavedFilterDrag() {
    _savedFilterDrag.stop();
  }

  void _updateSavedFilterDrag(double delta) {
    final next = _savedFilterDrag.value + delta;
    const limit = 120.0;
    final resisted = next.abs() <= limit
        ? next
        : next.sign * (limit + (next.abs() - limit) * 0.18);
    _savedFilterDrag.value = resisted.clamp(-150.0, 150.0).toDouble();
  }

  void _endSavedFilterDrag({
    required bool likedPage,
    required double velocity,
  }) {
    final drag = _savedFilterDrag.value;
    final effectiveVelocity = velocity.abs() >= 180
        ? velocity
        : drag.abs() >= 52
            ? (drag < 0 ? -180.0 : 180.0)
            : velocity;
    final current = likedPage ? _likedFilter : _favoritesFilter;
    final next = nextRtlSwipeFilterIndex(current, effectiveVelocity, 5);
    if (next != current) {
      _savedFilterDirection.value = effectiveVelocity < 0 ? 1 : -1;
      setState(() {
        if (likedPage) {
          _likedFilter = next;
        } else {
          _favoritesFilter = next;
        }
      });
    }
    _savedFilterDrag.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 157.9, damping: 25.1),
        _savedFilterDrag.value,
        0,
        velocity,
      ),
    );
  }

  void _changeSavedFilter({required bool likedPage, required int value}) {
    final current = likedPage ? _likedFilter : _favoritesFilter;
    if (value == current) return;
    final forward = (value - current + 5) % 5;
    final backward = (current - value + 5) % 5;
    _savedFilterDirection.value = forward <= backward ? 1 : -1;
    setState(() {
      if (likedPage) {
        _likedFilter = value;
      } else {
        _favoritesFilter = value;
      }
    });
  }


  // ---------- Likes ----------
  Widget _likedPage(Dictionary d) {
    final mine = d.entries.where((e) => liked.contains(e.ar)).toList();
    final savedRoots = PersianRoots.index(d)
        .where((row) => liked.contains('root:${row.word}'))
        .toList();
    final savedProverbs = proverbs.where((p) =>
      liked.contains('proverb:${p.$1}') || liked.contains(p.$1)
    ).toList();
    final savedPoems = liked.where((key) => key.startsWith('poem:')).toList();
    final savedBooks = liked.where((key) => key.startsWith('book:')).toList();
    final wordsVisible = _likedFilter == 0;
    final proverbsVisible = _likedFilter == 1;
    final poemsVisible = _likedFilter == 2;
    final booksVisible = _likedFilter == 3;
    final rootsVisible = _likedFilter == 4;
    final isEmpty = (!wordsVisible || mine.isEmpty) &&
        (!proverbsVisible || savedProverbs.isEmpty) &&
        (!poemsVisible || savedPoems.isEmpty) &&
        (!booksVisible || savedBooks.isEmpty) &&
        (!rootsVisible || savedRoots.isEmpty);

    return _pageShell(
      'پسندیده‌ها',
      GestureDetector(
        onHorizontalDragStart: (_) => _beginSavedFilterDrag(),
        onHorizontalDragUpdate: (details) => _updateSavedFilterDrag(details.delta.dx),
        onHorizontalDragEnd: (details) => _endSavedFilterDrag(
          likedPage: true,
          velocity: details.primaryVelocity ?? 0,
        ),
        onHorizontalDragCancel: () => _endSavedFilterDrag(
          likedPage: true,
          velocity: 0,
        ),
        child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            _savedFilterBar(
              selected: _likedFilter,
              onChanged: (value) => _changeSavedFilter(likedPage: true, value: value),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _savedFilterContent(
                _likedFilter,
                isEmpty
                    ? Center(
                        child: Text(
                          'موردی در این دسته پسندیده نشده است.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: pal.muted, height: 1.9),
                        ),
                      )
                    : edgeFade(
                        child: ListView(
                          padding: const EdgeInsets.only(bottom: kNavClearance),
                          children: [
                            if (wordsVisible)
                              for (final e in mine) _pairRow(e),
                            if (rootsVisible)
                              for (final row in savedRoots) _savedRootRow(row),
                            if (proverbsVisible)
                              for (final p in savedProverbs) _savedProverbRow(p),
                            if (poemsVisible)
                              for (final poem in savedPoems) _savedPoemRow(poem, d),
                            if (booksVisible)
                              for (final book in savedBooks) _savedBookRow(book, d),
                          ],
                        ),
                      ),
              ),
            ),
          ],
        ),
      )),
    );
  }

  // ---------- Bookmarks ----------
  Widget _favoritesPage(Dictionary d) {
    final favs = d.entries.where((e) => favorites.contains(e.ar)).toList();
    final savedRoots = PersianRoots.index(d)
        .where((row) => favorites.contains('root:${row.word}'))
        .toList();
    final savedProverbs = proverbs.where((p) =>
      favorites.contains('proverb:${p.$1}') || favorites.contains(p.$1)
    ).toList();
    final savedPoems = favorites.where((key) => key.startsWith('poem:')).toList();
    final savedBooks = favorites.where((key) => key.startsWith('book:')).toList();
    final wordsVisible = _favoritesFilter == 0;
    final proverbsVisible = _favoritesFilter == 1;
    final poemsVisible = _favoritesFilter == 2;
    final booksVisible = _favoritesFilter == 3;
    final rootsVisible = _favoritesFilter == 4;
    final isEmpty = (!wordsVisible || favs.isEmpty) &&
        (!proverbsVisible || savedProverbs.isEmpty) &&
        (!poemsVisible || savedPoems.isEmpty) &&
        (!booksVisible || savedBooks.isEmpty) &&
        (!rootsVisible || savedRoots.isEmpty);

    return _pageShell(
      'نشان‌شده',
      GestureDetector(
        onHorizontalDragStart: (_) => _beginSavedFilterDrag(),
        onHorizontalDragUpdate: (details) => _updateSavedFilterDrag(details.delta.dx),
        onHorizontalDragEnd: (details) => _endSavedFilterDrag(
          likedPage: false,
          velocity: details.primaryVelocity ?? 0,
        ),
        onHorizontalDragCancel: () => _endSavedFilterDrag(
          likedPage: false,
          velocity: 0,
        ),
        child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            _savedFilterBar(
              selected: _favoritesFilter,
              onChanged: (value) => _changeSavedFilter(likedPage: false, value: value),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _savedFilterContent(
                _favoritesFilter,
                isEmpty
                    ? Center(
                        child: Text(
                          'موردی در این دسته نشان نشده است.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: pal.muted, height: 1.9),
                        ),
                      )
                    : edgeFade(
                        child: ListView(
                          padding: const EdgeInsets.only(bottom: kNavClearance),
                          children: [
                            if (wordsVisible)
                              for (final e in favs) _pairRow(e),
                            if (rootsVisible)
                              for (final row in savedRoots) _savedRootRow(row),
                            if (proverbsVisible)
                              for (final p in savedProverbs) _savedProverbRow(p),
                            if (poemsVisible)
                              for (final poem in savedPoems) _savedPoemRow(poem, d),
                            if (booksVisible)
                              for (final book in savedBooks) _savedBookRow(book, d),
                          ],
                        ),
                      ),
              ),
            ),
          ],
        ),
      )),
    );
  }

  Widget _savedRootRow(PersianLexeme row) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      leading: Icon(LucideIcons.gitBranch, color: pal.sel),
      title: Text(
        row.word,
        textAlign: TextAlign.right,
        textDirection: TextDirection.rtl,
        style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        'بن‌واژه: ${row.base}',
        textAlign: TextAlign.right,
        textDirection: TextDirection.rtl,
        style: TextStyle(color: pal.muted, fontSize: 11.5),
      ),
      trailing: Icon(LucideIcons.chevronLeft, color: pal.muted, size: 17),
      onTap: () => _showRootPopup(row.word),
    );
  }

  Widget _savedBookRow(String key, Dictionary dictionary) {
    final path = key.substring('book:'.length);
    final future = _savedBookCatalog ??= GanjoorData.bookCatalog();
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        Map<String, dynamic>? row;
        for (final item in snapshot.data ?? const <Map<String, dynamic>>[]) {
          final full = (item['FullUrl'] ?? item['fullUrl'] ?? '')
              .toString()
              .replaceFirst(RegExp(r'^/'), '');
          if (full == path) {
            row = item;
            break;
          }
        }
        final title = (row?['Title'] ?? row?['title'] ?? row?['Name'] ??
                row?['name'] ?? path.split('/').last)
            .toString();
        final poet = (row?['PoetName'] ?? row?['PoetNickname'] ??
                row?['poetName'] ?? '')
            .toString();
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          leading: Icon(LucideIcons.notebookPen, color: pal.sel),
          title: Text(
            title,
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
            style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700),
          ),
          subtitle: poet.isEmpty
              ? null
              : Text(
                  poet,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(color: pal.muted, fontSize: 11.5),
                ),
          trailing: Icon(LucideIcons.chevronLeft, color: pal.muted, size: 17),
          onTap: () => _open(GanjoorNodePage(
            title: title,
            path: path,
            depth: 1,
            dictionary: dictionary,
            liked: liked,
            favorites: favorites,
            onToggleLike: _toggleLike,
            onToggleBookmark: _toggleFav,
            onOpenEntry: _showEntry,
          )),
        );
      },
    );
  }

  Widget _savedPoemRow(String key, Dictionary dictionary) {
    final value = key.substring('poem:'.length);
    final marker = value.lastIndexOf('#');
    if (marker <= 0) return const SizedBox.shrink();
    final path = value.substring(0, marker);
    final coupletIndex = int.tryParse(value.substring(marker + 1)) ?? 0;
    return FutureBuilder<Map<String, dynamic>>(
      future: GanjoorData.json(path),
      builder: (context, snapshot) {
        final data = snapshot.data;
        final poemTitle = data?['Title']?.toString() ?? 'شعر ذخیره‌شده';
        final fullTitle = data?['FullTitle']?.toString() ?? poemTitle;
        final pathParts = fullTitle
            .split(RegExp(r'\s*[»›>]+\s*'))
            .where((part) => part.trim().isNotEmpty)
            .toList();
        final breadcrumb = pathParts.join('  ›  ');
        final bookTitle = pathParts.length > 1 ? pathParts[1] : poemTitle;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          leading: Icon(LucideIcons.fileText, color: pal.sel),
          title: Text(
            bookTitle,
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
            style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '$breadcrumb  ·  بیت ${faNum(coupletIndex + 1)}',
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: pal.muted, fontSize: 11.5, height: 1.6),
          ),
          trailing: Icon(LucideIcons.chevronLeft, color: pal.muted, size: 17),
          onTap: () => _open(GanjoorPoemPage(
            title: poemTitle,
            path: path,
            dictionary: dictionary,
            liked: liked,
            favorites: favorites,
            onToggleLike: _toggleLike,
            onToggleBookmark: _toggleFav,
            onOpenEntry: _showEntry,
          )),
        );
      },
    );
  }

  Widget _savedProverbRow((String, String) proverb) {
    final key = 'proverb:${proverb.$1}';
    return InkWell(
      onTap: () => _showProverb(proverb.$1, proverb.$2),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(proverb.$1,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: pal.ink, fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(proverb.$2,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: pal.muted, fontSize: 12.5)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            LikeBookmarkButtons(
              liked: liked.contains(key) || liked.contains(proverb.$1),
              bookmarked: favorites.contains(key) || favorites.contains(proverb.$1),
              onToggleLike: () => _toggleLike(key),
              onToggleBookmark: () => _toggleFav(key),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Sections (all features) ----------
  Widget _ganjoorPage(Dictionary d) => GanjoorPage(
    dictionary: d,
    liked: liked,
    favorites: favorites,
    onToggleLike: _toggleLike,
    onToggleBookmark: _toggleFav,
    onOpenEntry: _showEntry,
  );

  Widget _sectionsPage(Dictionary d) {
    final interactiveTiles = <(IconData, String, VoidCallback)>[
      (LucideIcons.award, 'یادگیری من', () => _pushPage(_learningPage())),
    ];
    final utilityTiles = <(IconData, String, VoidCallback)>[
      (
        LucideIcons.alignLeft,
        'نیم‌فاصله',
        () => _open(const NimeFaselePage()),
      ),
      (
        LucideIcons.keyboard,
        'صفحه‌کلید سورن',
        () => _open(const KeyboardGuidePage()),
      ),
      (
        LucideIcons.info,
        'دربارهٔ سورن',
        () => _open(const AboutSourenPage()),
      ),
      (
        LucideIcons.circleHelp,
        'راهنمای استفاده',
        () => _open(const UsageGuidePage()),
      ),
    ];

    Widget tile(
      (IconData, String, VoidCallback) item,
      double width,
      double height,
      int index, {
      bool compact = false,
    }) {
      return SizedBox(
        width: width,
        height: height,
        child: Enter(
          index: index,
          child: Pressable(
            onTap: item.$3,
            child: Container(
              decoration: BoxDecoration(
                color: pal.pillC,
                borderRadius: BorderRadius.circular(capR(compact ? width : height)),
              ),
              padding: EdgeInsets.symmetric(horizontal: compact ? 3 : 8, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(item.$1, size: compact ? 21 : 32, color: pal.ink),
                  SizedBox(height: compact ? 5 : 11),
                  Text(
                    item.$2,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 10.5 : 15,
                      height: 1.25,
                      color: pal.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return _pageShell(
      'بخش‌ها',
      edgeFade(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final tileWidth = (constraints.maxWidth - 14) / 2;
                    final tileHeight = tileWidth / 2.0;
                    return Enter(
                      index: 0,
                      child: Pressable(
                        onTap: () => _pushPage(_categoriesPage(d)),
                        child: Container(
                          height: tileHeight,
                          decoration: BoxDecoration(
                            color: pal.pillC,
                            borderRadius: BorderRadius.circular(capR(tileHeight)),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: Row(
                            children: [
                              Icon(LucideIcons.grid3x3, size: 36, color: pal.ink),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'دسته‌بندی‌ها',
                                      style: TextStyle(
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.w700,
                                        color: pal.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      'واژه‌ها بر پایهٔ زمینه و پیشه — ${faNum(catOrder.length)} دسته',
                                      style: TextStyle(fontSize: 12.5, color: pal.muted),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(LucideIcons.chevronLeft, size: 17, color: pal.muted),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = (constraints.maxWidth - 14) / 2;
                    final height = width / 2.0;
                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (var i = 0; i < interactiveTiles.length; i++)
                          tile(interactiveTiles[i], width, height, i + 1),
                      ],
                    );
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24 + kNavClearance),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const spacing = 8.0;
                    final width = (constraints.maxWidth - spacing * 3) / 4;
                    final height = width * 1.12;
                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        for (var i = 0; i < utilityTiles.length; i++)
                          tile(
                            utilityTiles[i],
                            width,
                            height,
                            interactiveTiles.length + i + 1,
                            compact: true,
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Categories ----------
  Widget _categoriesPage(Dictionary d) {
    return _pageShell(
      'دسته‌بندی‌ها',
      edgeFade(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
          children: [
            for (var i = 0; i < catOrder.length; i++)
              Enter(
                index: i,
                child: Pressable(
                  onTap: () => _pushPage(_categoryWordsPage(d, catOrder[i])),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      color: pal.pillC,
                      borderRadius: BorderRadius.circular(capR(49)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          catMeta[catOrder[i]]!.$1,
                          size: 27,
                          color: pal.ink,
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Text(
                            catMeta[catOrder[i]]!.$2,
                            style: TextStyle(fontSize: 16, color: pal.ink),
                          ),
                        ),
                        Text(
                          '${faNum(categories.inCategory(d, catOrder[i]).length)} واژه',
                          style: TextStyle(fontSize: 13, color: pal.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      back: true,
    );
  }

  Widget _categoryWordsPage(Dictionary d, String catId) {
    final items = categories.inCategory(d, catId);
    return _pageShell(
      catMeta[catId]!.$2,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: items.isEmpty
            ? Center(
                child: Text(
                  'در این دسته هنوز واژه‌ای نیست',
                  style: TextStyle(color: pal.muted),
                ),
              )
            : _pairList(items),
      ),
      back: true,
    );
  }

  // ---------- Word of the day ----------
  Widget _dailyPage(Dictionary d) {
    final e = dailyWordFor(d.entries, DateTime.now());
    if (e == null) {
      return _pageShell(
        'واژهٔ روز',
        Center(
          child: Text(
            'در پایگاه واژه‌ها، واژه‌ای با برابر فارسی موجود نیست.',
            textAlign: TextAlign.center,
            style: TextStyle(color: pal.muted, height: 1.8),
          ),
        ),
        back: true,
      );
    }
    return _pageShell(
      'واژهٔ روز',
      Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                e.ar,
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'برابر فارسی',
                style: TextStyle(color: pal.muted, fontSize: 15),
              ),
              const SizedBox(height: 14),
              Text(
                e.fa.join('، '),
                style: const TextStyle(fontSize: 19, height: 1.7),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 22),
              Pressable(
                onTap: () => _showEntry(e),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: pal.pillC,
                    borderRadius: BorderRadius.circular(capR(52)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'دیدن واژه',
                        style: TextStyle(
                          color: pal.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Icon(
                        LucideIcons.arrowLeft,
                        size: 17,
                        color: pal.accent,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      back: true,
    );
  }

  // ---------- My learning ----------
  Widget _learningPage() {
    return _pageShell(
      'یادگیری من',
      FutureBuilder<Map<String, dynamic>?>(
        future: SharedFiles.readJson('learned.json'),
        builder: (_, snap) {
          final j = snap.data;
          if (j == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Text(
                  'صفحه‌کلید سورن از انتخاب‌ها و اصلاح‌های شما روی همین دستگاه یاد می‌گیرد.\nهنوز چیزی نیاموخته است؛ با صفحه‌کلید سورن بنویسید تا اینجا ببینید چه یاد گرفته.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: pal.muted, height: 1.9),
                ),
              ),
            );
          }
          final counts = (j['counts'] as Map?) ?? {};
          final history = (j['history'] as List?) ?? [];
          final top = counts.entries.toList()
            ..sort((a, b) => (b.value as num).compareTo(a.value as num));
          return edgeFade(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'شمار اصلاح‌های پذیرفته‌شده: ${faNum(history.length)}',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 6),
                Text(
                  'واژه‌های آموخته‌شده: ${faNum(counts.length)}',
                  style: const TextStyle(fontSize: 16),
                ),
                const Divider(height: 30),
                const Text(
                  'پرکاربردترین‌ها نزد شما',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                for (final t in top.take(15))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '${t.key} — ${faNum(t.value)} بار',
                      style: TextStyle(color: pal.muted),
                    ),
                  ),
                const SizedBox(height: 18),
                Pressable(
                  onTap: () async {
                    final f = await SharedFiles.file('learned.json');
                    if (await f.exists()) await f.delete();
                    setState(() {});
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: pal.pillC,
                      borderRadius: BorderRadius.circular(capR(48)),
                      border: Border.all(color: pal.div.withValues(alpha: .7)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.trash2, size: 17, color: pal.accent),
                        const SizedBox(width: 9),
                        Text(
                          'پاک‌کردن آموخته‌ها',
                          style: TextStyle(
                            color: pal.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      back: true,
    );
  }

  // ---------- User profile ----------
  static const _badgeMeta = <String, (IconData, String, String)>{
    'member': (LucideIcons.badgeCheck, 'عضو سورن', 'با نمایه وارد شده‌اید'),
    'firstLike': (LucideIcons.heart, 'نخستین پسند', 'نخستین واژه را بپسندید'),
    'tenBookmarks': (LucideIcons.bookmark, 'نشان‌گذار حرفه‌ای', '۱۰ واژه را نشان کنید'),
    'threeHundred': (LucideIcons.award, 'نشان سیصد امتیاز', 'به ۳۰۰ امتیاز برسید'),
    'firstBookmark': (LucideIcons.bookmark, 'نخستین نشان', 'یک واژه نشان کنید'),
    'liker': (LucideIcons.heart, 'دل‌باختهٔ واژه', '۱۰ واژه را بپسندید'),
    'keyboardStudent': (
      LucideIcons.keyboard,
      'شاگرد صفحه‌کلید',
      '۲۰ اصلاح صفحه‌کلید را بپذیرید',
    ),
    'hundred': (LucideIcons.star, 'باشگاه صدتایی‌ها', 'به ۱۰۰ امتیاز برسید'),
    'collector': (LucideIcons.archive, 'گنجینه‌دار', '۲۵ واژه نشان کنید'),
    'fiftyBookmarks': (LucideIcons.archive, 'گنجینه‌دار بزرگ', '۵۰ واژه را نشان کنید'),
  };

  /// One badge tile: full-width row cell, earned = filled with a
  /// check. Tapping it slides its description down from the top of
  /// the screen like a notification (round 3 §17).
  Widget _badgeTile(
    String id, {
    required bool loggedIn,
    required int favorites,
    required int likes,
    required int corrections,
    required int score,
  }) {
    final earned = badgeEarned(
      id,
      loggedIn: loggedIn,
      favorites: favorites,
      likes: likes,
      corrections: corrections,
      score: score,
    );
    final meta = _badgeMeta[id]!;
    return Pressable(
      onTap: () => showTopBanner(context, title: meta.$2, message: meta.$3),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: earned ? pal.sel : pal.pillC,
          borderRadius: BorderRadius.circular(capR(46)),
        ),
        child: Row(
          children: [
            Icon(meta.$1, size: 19, color: earned ? pal.bg : pal.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                meta.$2,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  color: earned ? pal.bg : pal.muted,
                  fontWeight: earned ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
            if (earned) Icon(LucideIcons.check, size: 16, color: pal.bg),
          ],
        ),
      ),
    );
  }

  Widget _profilePage(Dictionary d) {
    final score = profileScore(
      favorites: favorites.length,
      likes: liked.length,
      learnedWords: learnedWords,
      corrections: learnedCorrections,
    );
    final next = nextLevelAt(score);
    final levelIndex = levelThresholds.lastIndexWhere((t) => score >= t.$1);
    final currentLevel = levelThresholds[levelIndex];
    final earnedBadges = badgeIds.where((id) => badgeEarned(
      id,
      loggedIn: false,
      favorites: favorites.length,
      likes: liked.length,
      corrections: learnedCorrections,
      score: score,
    )).length;
    final earnedArioItems = ArioGamificationState.achievements
        .where((achievement) => arioGame.unlockedAchievements.contains(achievement.id))
        .toList(growable: false);
    final earnedArioAchievements = earnedArioItems.length;
    final profileCard = ShareCardData(
      title: 'نمایهٔ شخصی من',
      lines: [
        'امتیاز کل: ${faNum(score)}',
        'سطح فعلی: ${currentLevel.$2}',
        'نشان‌های سورن: ${faNum(earnedBadges)} از ${faNum(badgeIds.length)}',
        'دستاوردهای آریو: ${faNum(earnedArioAchievements)} از ${faNum(ArioGamificationState.achievements.length)}',
        'واژه‌های نشان‌شده: ${faNum(favorites.length)}',
        'واژه‌های پسندیده: ${faNum(liked.length)}',
        'واژه‌های آموخته‌شده: ${faNum(learnedWords)}',
        'اصلاح‌های پذیرفته‌شده: ${faNum(learnedCorrections)}',
        'بهترین زنجیره آریو: ${faNum(arioGame.bestStreak)} روز',
        'رکورد نبرد شبح: ${faNum(arioGame.bestBattleScore)}',
      ],
      caption: 'نمایهٔ بدون کلید ورودنت سورن و آریو · داده‌های ذخیره‌شده روی همین دستگاه',
      isProfile: true,
      profileScore: score,
      profileLevel: currentLevel.$2,
      profileAvatarIcon: _arioAvatarIcon(arioGame.avatarId),
      profileAvatarColor: _arioAvatarColor(arioGame.avatarTone),
    );
    final progress = next == null
        ? 1.0
        : (score - currentLevel.$1) / (next - currentLevel.$1);
    return _pageShell(
      'نمایهٔ کاربری',
      edgeFade(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 28 + kNavClearance),
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                // Match the height of one tile in the sections grid.
                final tileHeight = ((constraints.maxWidth - 14) / 2) / 2.0;
                return Container(
                  height: tileHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    color: pal.cardC,
                    borderRadius: BorderRadius.circular(capR(tileHeight)),
                    border: Border.all(color: pal.div),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('نمایهٔ شخصی', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: pal.ink)),
                    const SizedBox(height: 4),
                    Text('پیکرک مشترک سورن و آریو', style: TextStyle(color: pal.muted, fontSize: 12.5)),
                    const SizedBox(height: 8),
                    Pressable(
                      onTap: accountBusy ? null : _showAccountDialog,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                        decoration: BoxDecoration(
                          color: pal.pillC,
                          borderRadius: BorderRadius.circular(capR(34)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              accountUser == null ? LucideIcons.user : LucideIcons.badgeCheck,
                              size: 15,
                              color: accountUser == null ? pal.muted : pal.sel,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                accountBusy
                                    ? 'در حال بررسی حساب…'
                                    : accountUser == null
                                        ? 'ورود یا ساخت حساب'
                                        : (accountUser?['email']?.toString() ??
                                            accountUser?['username']?.toString() ??
                                            'حساب مشترک متصل است'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: accountUser == null ? pal.ink : pal.sel,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(LucideIcons.arrowLeft, size: 13, color: pal.muted),
                          ],
                        ),
                      ),
                    ),
                  ],
                )),
              ]),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final squareHeight = (constraints.maxWidth - 14) / 2 / 2.0;
                return Container(
                  height: squareHeight * 2,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: pal.sel,
                    borderRadius: BorderRadius.circular(capR(48)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text('امتیاز کل', style: TextStyle(fontSize: 13, color: pal.bg.withValues(alpha: .82))),
                        Text(currentLevel.$2, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: pal.bg)),
                      ]),
                      AnimatedValue(
                        value: score.toDouble(),
                        builder: (v) => Text(faNum(v.round()), style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: pal.bg)),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(capR(18)),
                        child: AnimatedValue(
                          value: progress,
                          builder: (v) => LinearProgressIndicator(
                            value: v,
                            minHeight: 8,
                            backgroundColor: pal.bg.withValues(alpha: .22),
                            color: pal.bg,
                          ),
                        ),
                      ),
                      Text(
                        next == null ? 'به بالاترین سطح رسیده‌اید' : '${faNum(next - score)} امتیاز تا سطح بعد',
                        style: TextStyle(fontSize: 11.5, color: pal.bg.withValues(alpha: .82)),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _LevelProgressionStrip(
              levels: levelThresholds,
              currentIndex: levelIndex,
            ),
            const SizedBox(height: 18),
            Text('رکوردهای شخصی', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: pal.ink)),
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 7),
              decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(180))),
              child: Column(children: [
                _statRow('بهترین زنجیره آریو', arioGame.bestStreak),
                _statRow('رکورد زنجیرهٔ پاسخ درست', arioBestStreak),
                _statRow('رکورد نبرد شبح', arioGame.bestBattleScore, last: true),
              ]),
            ),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('نشان‌های سورن', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: pal.ink)),
              Text('${faNum(earnedBadges)} از ${faNum(badgeIds.length)}', style: TextStyle(fontSize: 11.5, color: pal.muted)),
            ]),
            const SizedBox(height: 10),
            Column(children: [
              for (var r = 0; r < (badgeIds.length + 1) ~/ 2; r++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Row(children: [
                    Expanded(child: _badgeTile(
                      badgeIds[r * 2],
                      loggedIn: false,
                      favorites: favorites.length,
                      likes: liked.length,
                      corrections: learnedCorrections,
                      score: score,
                    )),
                    const SizedBox(width: 9),
                    if (r * 2 + 1 < badgeIds.length)
                      Expanded(child: _badgeTile(
                        badgeIds[r * 2 + 1],
                        loggedIn: false,
                        favorites: favorites.length,
                        likes: liked.length,
                        corrections: learnedCorrections,
                        score: score,
                      ))
                    else
                      const Spacer(),
                  ]),
                ),
            ]),
            const SizedBox(height: 18),
            Text('آمار سورن', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: pal.ink)),
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 7),
              decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(180))),
              child: Column(children: [
                _statRow('واژه‌های نشان‌شده', favorites.length),
                _statRow('واژه‌های پسندیده', liked.length),
                _statRow('واژه‌های آموختهٔ صفحه‌کلید', learnedWords),
                _statRow('اصلاح‌های پذیرفته‌شده', learnedCorrections, last: true),
              ]),
            ),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('دستاوردهای آریو', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: pal.ink)),
              Text('${faNum(earnedArioAchievements)} دریافت‌شده', style: TextStyle(fontSize: 11.5, color: pal.muted)),
            ]),
            const SizedBox(height: 9),
            if (earnedArioItems.isEmpty)
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(34))),
                child: Text('هنوز دستاوردی باز نشده است؛ پیشرفت آموزشی آریو به‌تدریج اینجا ثبت می‌شود.', style: TextStyle(color: pal.muted, fontSize: 12, height: 1.7)),
              )
            else
              for (final achievement in earnedArioItems.take(3))
                _arioAchievementItem(achievement),
            const SizedBox(height: 8),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 64),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                  backgroundColor: pal.cardC,
                  foregroundColor: pal.ink,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(capR(64)),
                    side: BorderSide(color: pal.div),
                  ),
                ),
                icon: Icon(Symbols.share_rounded, size: 19, color: pal.accent),
                label: const Text('ساخت کارت نمایه'),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  sheetAnimationStyle: const AnimationStyle(
        curve: Motion.bouncy,
        reverseCurve: Motion.snappy,
        duration: Motion.slow,
        reverseDuration: Motion.base,
      ),
      isScrollControlled: true,
                  useSafeArea: true,
                  backgroundColor: pal.bg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(capR(56)),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  builder: (_) => PopupSheetFrame(child: (LiquidGlass(radius: capR(52), child: _ShareSheet(card: profileCard)))),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(child: Text('بدون حساب برخط؛ فقط داده‌های شخصی همین دستگاه', style: TextStyle(color: pal.muted, fontSize: 11))),
          ],
        ),
      ),
    );
  }


  Widget _statRow(String label, int value, {bool last = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: last ? 12 : 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 14.5, color: pal.ink)),
          Text(
            faNum(value),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: pal.ink,
            ),
          ),
        ],
      ),
    );
  }

  /// Custom capsule toggle (replaces Material SwitchListTile): title +
  /// subtitle with an animated pill switch whose knob slides to the
  /// reading-direction end when on.
  Widget _toggleRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        AppHaptics.selection();
        onChanged(!value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: pal.muted,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            AnimatedContainer(
              duration: Motion.base,
              curve: Motion.curve,
              width: 54,
              height: 32,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value ? pal.sel : pal.div,
                borderRadius: BorderRadius.circular(capR(32)),
              ),
              child: AnimatedAlign(
                duration: Motion.base,
                curve: Motion.curve,
                alignment: value
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: pal.bg,
                    borderRadius: BorderRadius.circular(capR(26)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Settings ----------
  Widget _settingsPage(Dictionary d) {
    return _pageShell(
      'پیکربندی',
      edgeFade(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 22 + kNavClearance),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('قابلیت‌ها', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
            ),
            const SizedBox(height: 8),
            _toggleRow(
              title: 'جایگزینی حروف و اعداد عربی با فارسی',
              subtitle: 'حروف عربی و رقم‌های عربی‌هندی هنگام نوشتن به شکل فارسی تبدیل می‌شوند',
              value: settings.replaceArabic,
              onChanged: (v) async {
                setState(() => settings.replaceArabic = v);
                await _persistSettings();
              },
            ),
            _toggleRow(
              title: 'اصلاح خودکار املایی',
              subtitle: 'نیم‌فاصله، همزهٔ اضافه و مانند آن هنگام زدن فاصله',
              value: settings.autoCorrect,
              onChanged: (v) async {
                setState(() => settings.autoCorrect = v);
                await _persistSettings();
              },
            ),
            _toggleRow(
              title: 'بازخورد لمسی',
              subtitle: 'هماهنگ با لمس، انتخاب، پاسخ‌ها و پاداش‌ها؛ در کنار تنظیم دستگاه',
              value: settings.hapticsEnabled,
              onChanged: (v) async {
                setState(() => settings.hapticsEnabled = v);
                await _persistSettings();
              },
            ),
            _toggleRow(
              title: 'صدای واژه‌ها و تمرین‌ها',
              subtitle: 'پخش تلفظ واژه‌ها و فعال‌بودن تمرین شنیداری',
              value: settings.soundEnabled,
              onChanged: (v) async {
                setState(() => settings.soundEnabled = v);
                await _persistSettings();
                if (!v) await SharedFiles.stopWordAudio();
              },
            ),
            _toggleRow(
              title: 'فعال‌سازی آریو',
              subtitle: 'نمایش آیکون مستقل آریو در فهرست برنامه‌ها؛ داده‌های آن جدا نگهداری می‌شوند',
              value: arioEnabled,
              onChanged: _setArioState,
            ),
            const Divider(height: 32),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'رفتار صفحه‌کلید',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: capsuleGroup<String>(
                options: const [
                  ('short', 'کوتاه'),
                  ('normal', 'معمولی'),
                  ('tall', 'بلند'),
                ],
                value: settings.kbHeight,
                onChanged: (v) async {
                  setState(() => settings.kbHeight = v);
                  await _persistSettings();
                  if (mounted) {
                    showTopBanner(
                      context,
                      title: 'تنظیم ذخیره شد',
                      message: 'ارتفاع صفحه‌کلید با بازشدن دوبارهٔ صفحه‌کلید اعمال می‌شود',
                    );
                  }
                },
              ),
            ),
            const Divider(height: 32),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'ظاهر و نمایش',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: capsuleGroup<String>(
                options: const [('light', 'روشن (کرم)'), ('dark', 'تیره')],
                value: settings.theme,
                onChanged: (v) async {
                  setState(() => settings.theme = v);
                  await _persistSettings();
                },
              ),
            ),
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'اندازهٔ نوشته‌ها',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: capsuleGroup<String>(
                options: const [
                  ('small', 'کم'),
                  ('normal', 'معمولی'),
                  ('large', 'زیاد'),
                ],
                value: settings.textSize,
                onChanged: (v) async {
                  setState(() => settings.textSize = v);
                  await _persistSettings();
                },
              ),
            ),
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'جهت نمایش',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: capsuleGroup<String>(
                options: const [('rtl', 'راست‌چین'), ('ltr', 'چپ‌چین')],
                value: settings.direction,
                onChanged: (v) async {
                  setState(() => settings.direction = v);
                  await _persistSettings();
                },
              ),
            ),
            const Divider(height: 32),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('مدیریت صفحه‌کلید', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(LucideIcons.keyboard),
              title: const Text('فعال‌کردن صفحه‌کلید سورن'),
              subtitle: const Text('تنظیمات صفحه‌کلید اندروید باز می‌شود'),
              onTap: () => SharedFiles.openInputSettings(),
            ),
            ListTile(
              leading: const Icon(LucideIcons.repeat),
              title: const Text('برگزیدن صفحه‌کلید سورن به‌عنوان صفحه‌کلید کنونی'),
              onTap: () => SharedFiles.showKeyboardPicker(),
            ),
            const Divider(height: 32),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('پایگاه واژه‌ها', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(LucideIcons.refreshCw),
              title: const Text('به‌روزرسانی پایگاه واژه‌ها'),
              subtitle: Text(
                'نسخهٔ کنونی: ${faNum(d.version)}${d.fromUpdate ? ' (به‌روزشده)' : ' (همراه برنامه)'} — فایل JSON یا CSV برگزینید',
              ),
              onTap: () => _importDb(),
            ),
            ListTile(
              leading: const Icon(LucideIcons.download),
              title: const Text('به‌روزرسانی برخط پایگاه واژه‌ها'),
              subtitle: Text(
                'نسخهٔ کنونی: ${faNum(d.version)} — دریافت نسخهٔ تازه؛ هیچ دادهٔ شخصی ارسال نمی‌شود',
              ),
              trailing: dbSyncing
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : null,
              onTap: dbSyncing ? null : () => _syncDbNow(d),
            ),
            ListTile(
              leading: Icon(ganjoorPackInstalled ? LucideIcons.database : LucideIcons.download, color: pal.ink),
              title: const Text('پایگاه بدون کلید ورودنت گنجور'),
              subtitle: Text(ganjoorPackBusy
                  ? '${faNum(ganjoorPackReceived ~/ (1024 * 1024))} از ${faNum(ganjoorPackTotal ~/ (1024 * 1024))} مگابایت دریافت شده'
                  : ganjoorPackInstalled
                      ? 'نصب‌شده؛ شعرها و کتاب‌ها از پایگاه محلی خوانده می‌شوند'
                      : 'دانلود پایگاه کامل شعر و کتاب · حدود ۱۹۴ مگابایت'),
              trailing: ganjoorPackBusy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : TextButton(
                      onPressed: ganjoorPackInstalled ? _removeGanjoorPack : _downloadGanjoorPack,
                      child: Text(ganjoorPackInstalled ? 'حذف' : 'دانلود'),
                    ),
            ),
            if (ganjoorPackBusy)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: LinearProgressIndicator(
                  value: ganjoorPackTotal > 0 ? ganjoorPackReceived / ganjoorPackTotal : null,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(capR(6)),
                ),
              ),
            ListTile(
              leading: const Icon(LucideIcons.share2),
              title: const Text('خروجی از پایگاه واژه‌ها'),
              subtitle: const Text(
                'JSON پایگاه در حافظهٔ برنامه ذخیره و مسیرش نشان داده می‌شود',
              ),
              onTap: () => _exportDb(d),
            ),
            const Divider(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'درباره: سورن واژه‌نامه عربی به فارسی با صفحه‌کلیدی برای درست‌نویسی فارسی است. داده‌های نمایه، پسندیده‌ها، نشان‌شده‌ها و یادگیری صفحه‌کلید فقط روی دستگاه نگهداری می‌شوند و به سرور ارسال نمی‌شوند.',
                style: TextStyle(color: pal.muted, height: 1.9, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _syncDbNow(Dictionary current) async {
    setState(() => dbSyncing = true);
    final updated = await DictionarySync.syncFromServer(current);
    if (updated) {
      final refreshed = await Dictionary.load();
      if (mounted) setState(() => dict = refreshed);
    }
    if (mounted) {
      setState(() => dbSyncing = false);
      showTopBanner(
        context,
        title: updated ? 'به‌روزرسانی شد' : 'وضعیت پایگاه',
        message: updated ? 'پایگاه واژه‌ها به‌روز شد' : 'پایگاه به‌روز است یا دریافت آن ممکن نشد',
      );
    }
  }

  Future<void> _importDb() async {
    final content = await PickFile.pickTextFile();
    if (content == null || content.trim().isEmpty) return;
    // Words already in the live dictionary before this import — anything
    // else in the imported file is new in this update (Fresh page).
    final beforeArs = {
      for (final e in (dict?.entries ?? const <Entry>[])) e.ar,
    };
    try {
      Map<String, dynamic> data;
      if (content.trimLeft().startsWith('{')) {
        data = jsonDecode(content) as Map<String, dynamic>;
      } else {
        final entries = <Map<String, dynamic>>[];
        for (final line in const LineSplitter().convert(content)) {
          final parts = line.split(RegExp(r'[,;\t]'));
          if (parts.length >= 2 && parts[0].trim().isNotEmpty) {
            entries.add({
              'ar': parts[0].trim(),
              'fa': parts
                  .sublist(1)
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList(),
            });
          }
        }
        data = {'version': (dict?.version ?? 1) + 1, 'entries': entries};
      }
      await SharedFiles.writeJson('dataset_updated.json', data);
      await _load();
      final freshArs = <String>[];
      final seen = <String>{};
      for (final raw in (data['entries'] as List? ?? const [])) {
        final ar = (raw as Map?)?['ar']?.toString() ?? '';
        if (ar.isEmpty || !seen.add(ar) || beforeArs.contains(ar)) continue;
        freshArs.add(ar);
      }
      await SharedFiles.writeJson('fresh_words.json', {
        'version': data['version'],
        'words': freshArs,
      });
      if (mounted) {
        showTopBanner(context, title: 'به‌روزرسانی شد', message: 'پایگاه واژه‌ها به‌روز شد');
      }
    } catch (e) {
      if (mounted) {
        showTopBanner(context, title: 'فایل نامعتبر', message: 'این فایل خوانا نیست؛ JSON یا CSV درست برگزینید');
      }
    }
  }

  Future<void> _exportDb(Dictionary d) async {
    final f = await SharedFiles.file('dataset_export.json');
    await f.writeAsString(
      jsonEncode({
        'version': d.version,
        'entries': [
          for (final e in d.entries) {'ar': e.ar, 'fa': e.fa},
        ],
      }),
    );
    if (mounted) {
      showTopBanner(context, title: 'ذخیره شد', message: f.path);
    }
  }


  Future<void> _saveArioProgress() async {
    await SharedFiles.writeJson('ario_learning.json', {
      'curriculumVersion': 4,
      'completedStages': arioCompletedLessons.map((index) => index + 1).toList()..sort(),
      'completedLessons': arioCompletedLessons.toList()..sort(),
      'knownWords': arioKnownWords.toList(),
      'reviewWords': arioReviewWords.toList()..sort(),
      'completedWritingLessons': arioCompletedWritingLessons.toList()..sort(),
      'writingReviewDue': arioWritingReviewDue,
      'lastLesson': arioLastLesson,
      'quizIndex': arioQuizIndex,
      'bestStreak': arioBestStreak,
      'lab': arioLab.toJson(),
      'gamification': arioGame.toJson(),
    });
    final current = dict;
    if (current != null) await _refreshWidgetSnapshot(current);
  }

  Future<void> _refreshWidgetSnapshot(Dictionary dictionary) async {
    final lessonCount = arioCurriculum?.stages.length ?? 0;
    final nextLesson = _nextArioLesson(lessonCount);
    final stages = arioCurriculum?.stages
            .where((stage) => stage.level == nextLesson + 1)
            .toList() ??
        const <ArioStagePlan>[];
    final title = stages.isEmpty ? 'درس ${nextLesson + 1}' : stages.first.title;
    final words = dictionary.entries
        .where((entry) => entry.hasFa)
        .map((entry) => (arabic: entry.ar, meaning: entry.fa.first))
        .toList(growable: false);
    final snapshot = SourenWidgetSnapshot.build(
      words: words,
      nextLesson: nextLesson,
      nextLessonTitle: title,
      completedLessons: arioCompletedLessons.length,
      lessonCount: lessonCount,
      bestAnswerStreak: arioBestStreak,
      knownWords: arioKnownWords,
      reviewWords: arioReviewWords,
      game: arioGame,
      lab: arioLab,
      theme: settings.theme,
    );
    await SharedFiles.writeWidgetSnapshot(snapshot.toJson());
  }

  void _handleWidgetAction(String action) {
    final current = dict;
    if (current == null) {
      _pendingWidgetAction = action;
      return;
    }
    switch (action) {
      case 'word_day':
        _open(_dailyPage(current));
        break;
      case 'flashcard':
        _openArioLabFlashcards(current);
        break;
      case 'continue_lesson':
        _openArioLesson(current, _nextArioLesson(arioCurriculum?.stages.length ?? 0));
        break;
      case 'smart_review':
        _openArioLabReview(current);
        break;
      case 'quick_challenge':
        _openArioGhostBattle(current.entries.where((entry) => entry.hasFa).toList(growable: false));
        break;
      case 'weekly_report':
        _open(_arioProfile(current));
        break;
      case 'active_event':
        _open(_arioEvents());
        break;
      case 'records':
        if (mounted) setState(() => tab = 4);
        break;
      case 'daily_goal':
      case 'home':
        if (mounted) setState(() => tab = 0);
        break;
    }
  }

  Future<void> _persistSettings() async {
    await SettingsStore.update(settings);
    final current = dict;
    if (current != null) await _refreshWidgetSnapshot(current);
  }

  void _showArioReward(String title, int pointsBefore, int coinsBefore, {bool levelUp = false}) {
    final earnedPoints = arioGame.points - pointsBefore;
    final earnedCoins = arioGame.coins - coinsBefore;
    if (earnedPoints <= 0 && earnedCoins <= 0) return;
    if (levelUp) { AppHaptics.levelUp(); } else { AppHaptics.reward(); }
    showTopBanner(context, title: title, message: 'پاداش به موجودی اضافه شد.', rewardPoints: earnedPoints, rewardCoins: earnedCoins);
  }

  void _recordArioActivity({
    int lessons = 0,
    int answers = 0,
    int correctAnswers = 0,
    int topicAnswers = 0,
  }) {
    final pointsBefore = arioGame.points, coinsBefore = arioGame.coins;
    setState(() {
      if (lessons > 0) arioGame.awardLesson(noMistakes: answers > 0 && correctAnswers >= answers);
      arioGame.recordActivity(
        DateTime.now(),
        lessons: lessons,
        answers: answers,
        correctAnswers: correctAnswers,
        topicAnswers: topicAnswers,
      );
      arioGame.refreshAchievements(
        knownWords: arioKnownWords.length,
        completedLessons: arioCompletedLessons.length,
      );
    });
    _showArioReward('پاداش فعالیت', pointsBefore, coinsBefore);
    _saveArioProgress();
  }

  void _recordArioGhostBattle(List<int> scoreTrack) {
    final pointsBefore = arioGame.points, coinsBefore = arioGame.coins;
    setState(() {
      arioGame.recordGhostBattle(DateTime.now(), scoreTrack);
      arioGame.refreshAchievements(
        knownWords: arioKnownWords.length,
        completedLessons: arioCompletedLessons.length,
      );
    });
    _showArioReward('پاداش نبرد شبح', pointsBefore, coinsBefore);
    _saveArioProgress();
  }

  void _openArioGhostBattle(List<Entry> entries) {
    _open(ArioSpeedChallengePage(
      entries: entries,
      mode: ArioChallengeMode.ghostBattle,
      initialBestStreak: arioBestStreak,
      initialBattleBest: arioGame.bestBattleScore,
      initialBattleTrack: arioGame.battleBestTrack,
      onBattleCompleted: _recordArioGhostBattle,
      onBestStreak: (value) {
        if (value <= arioBestStreak) return;
        setState(() => arioBestStreak = value);
        _saveArioProgress();
      },
    ));
  }

  Future<void> _loadGanjoorPackState() async {
    final installed = await GanjoorPack.isInstalled();
    if (mounted) setState(() => ganjoorPackInstalled = installed);
  }

  Future<void> _downloadGanjoorPack() async {
    if (ganjoorPackBusy) return;
    setState(() { ganjoorPackBusy = true; ganjoorPackReceived = 0; ganjoorPackTotal = 0; });
    try {
      await GanjoorPack.download(onProgress: (received, total) {
        if (mounted) setState(() { ganjoorPackReceived = received; ganjoorPackTotal = total; });
      });
      final installed = await GanjoorPack.isInstalled();
      if (mounted) {
        setState(() { ganjoorPackInstalled = installed; ganjoorPackBusy = false; });
        showTopBanner(
          context,
          title: installed ? 'نصب شد' : 'نصب تأیید نشد',
          message: installed ? 'پایگاه بدون کلید ورودنت گنجور نصب شد' : 'نصب پایگاه گنجور تأیید نشد',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => ganjoorPackBusy = false);
        showTopBanner(context, title: 'دریافت ناموفق', message: 'دریافت پایگاه گنجور ناموفق بود: $error');
      }
    }
  }

  Future<void> _removeGanjoorPack() async {
    if (ganjoorPackBusy) return;
    await GanjoorPack.remove();
    final installed = await GanjoorPack.isInstalled();
    if (mounted) {
      setState(() => ganjoorPackInstalled = installed);
      showTopBanner(context, title: 'حذف شد', message: 'پایگاه بدون کلید ورودنت گنجور حذف شد');
    }
  }

  Widget _arioResourcePill({required IconData icon, required int value, required Color color}) =>
      Pressable(onTap: () { if (mounted) setState(() => tab = 3); }, child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(28))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: color), const SizedBox(width: 4),
          AnimatedSwitcher(duration: Motion.base, switchInCurve: Motion.spring, transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
            child: Text(faNum(value), key: ValueKey<int>(value), style: TextStyle(color: pal.ink, fontSize: 11.5, fontWeight: FontWeight.w900))),
        ]),
      ));

  Widget _arioPageShell(String title, Widget body, {bool hideHeaderOnScroll = true, VoidCallback? headerAction}) => Directionality(
    textDirection: TextDirection.rtl,
    child: ScrollAwarePageShell(
      autoHide: hideHeaderOnScroll,
      headerHeight: 56,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 17, 20, 6),
        child: Row(children: [
          Expanded(
            child: title == 'home'
                ? Align(alignment: Alignment.centerRight, child: ArioLogo(width: 78, color: pal.ink))
                : Text(title == 'profile' ? 'نمایه' : title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
          ),
          _arioResourcePill(icon: LucideIcons.heart, value: arioGame.lives, color: pal.accent),
          const SizedBox(width: 5),
          _arioResourcePill(icon: LucideIcons.zap, value: arioGame.energy, color: pal.sel),
          if (title == 'profile')
            Pressable(
              onTap: accountBusy ? null : _showAccountDialog,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: pal.cardC,
                  borderRadius: BorderRadius.circular(capR(40)),
                ),
                alignment: Alignment.center,
                child: Icon(LucideIcons.user, color: pal.ink, size: 19),
              ),
            ),
          if (headerAction != null)
            Pressable(
              onTap: headerAction,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(32))),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(LucideIcons.target, color: pal.ink, size: 16),
                  const SizedBox(width: 6),
                  Text('نبرد شبح', style: TextStyle(color: pal.ink, fontSize: 11.5, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
        ]),
      ),
      body: body,
    ),
  );

  Widget _arioHome(Dictionary d) {
    final stages = arioCurriculum?.stages ?? const <ArioStagePlan>[];
    final lessonCount = stages.length;
    final currentLesson = _nextArioLesson(lessonCount);
    final completed = arioCompletedLessons.length;
    final visibleCount = (lessonCount - currentLesson).clamp(0, 7).toInt();
    // Stable pseudo-random positions: the nodes stay inside the central half
    // and do not jump around when the page rebuilds.
    final pathFractions = List<double>.generate(visibleCount, (i) {
      var seed = (i + 17) * 1103515245 + 12345;
      seed = (seed ^ (seed >> 11)) * 2654435761;
      final normalized = (seed & 0x7fffffff) / 0x7fffffff;
      return .25 + normalized * .50;
    });
    const pathStep = 112.0;
    final pathY = List<double>.generate(visibleCount, (i) => 42 + i * pathStep);
    return _arioPageShell(
      'home',
      edgeFade(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance),
          children: [
            Row(
              children: [
                Expanded(child: Text('مسیر یادگیری', style: TextStyle(color: pal.ink, fontSize: 20, fontWeight: FontWeight.w800))),
                Text('${faNum(completed)} از ${faNum(lessonCount)} درس', style: TextStyle(color: pal.muted, fontSize: 11.5)),
              ],
            ),
            const SizedBox(height: 16),
            if (visibleCount > 0)
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final pathHeight = 84.0 + (visibleCount - 1) * 112.0;
                  final points = List<Offset>.generate(
                    visibleCount,
                    (i) => Offset(width * pathFractions[i], pathY[i]),
                  );
                  return SizedBox(
                    height: pathHeight,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _ArioLearningPathPainter(points: points, color: pal.div),
                          ),
                        ),
                        for (var i = 0; i < visibleCount; i++)
                          Positioned(
                            left: width * pathFractions[i] - 32,
                            top: pathY[i] - 32,
                            width: 64,
                            height: 64,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(begin: .78, end: 1),
                              duration: Motion.pressUp + Duration(milliseconds: i * 24),
                              curve: Motion.spring,
                              builder: (context, value, child) => Transform.translate(
                                offset: Offset(0, 10 * (1 - value)),
                                child: Transform.scale(
                                  scale: value,
                                  child: Transform.rotate(
                                    angle: .025 * (1 - value),
                                    child: child,
                                  ),
                                ),
                              ),
                              child: _arioPathStageNode(
                                index: currentLesson + i,
                                isCompleted: arioCompletedLessons.contains(currentLesson + i),
                                isCurrent: currentLesson + i == currentLesson &&
                                    !arioCompletedLessons.contains(currentLesson + i),
                                onTap: arioCompletedLessons.contains(currentLesson + i) || currentLesson + i == currentLesson
                                    ? () => _openArioLesson(d, currentLesson + i)
                                    : null,
                              ),
                            ),
                          ),
                        for (var i = 0; i < visibleCount; i++)
                          Positioned(
                            left: (width * pathFractions[i] - 72).clamp(0.0, width - 144).toDouble(),
                            top: pathY[i] + 34,
                            width: 144,
                            height: 38,
                            child: IgnorePointer(
                              child: Text(
                                stages[currentLesson + i].title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: pal.muted,
                                  fontSize: 11,
                                  height: 1.35,
                                  fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text('هنوز مرحله‌ای برای نمایش آماده نیست.', textAlign: TextAlign.center, style: TextStyle(color: pal.muted)),
              ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.center,
              child: TextButton(
                onPressed: () => _open(_arioLearning(d)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: TextDirection.rtl,
                  children: [
                    Text('نمایش همهٔ مرحله‌ها', style: TextStyle(color: pal.muted, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 6),
                    Icon(LucideIcons.chevronLeft, color: pal.muted, size: 17),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _arioPathStageNode({
    required int index,
    required bool isCompleted,
    required bool isCurrent,
    required VoidCallback? onTap,
  }) {
    final borderColor = isCurrent ? pal.accent : pal.div;
    return Pressable(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isCompleted ? pal.pillC : pal.cardC,
          shape: BoxShape.circle,
          border: Border.all(color: borderColor, width: isCurrent ? 2.5 : 1.5),
          boxShadow: isCurrent
              ? [BoxShadow(color: pal.accent.withValues(alpha: .13), blurRadius: 12, spreadRadius: 1)]
              : null,
        ),
        child: Center(
          child: isCompleted
              ? Icon(LucideIcons.check, color: pal.ink, size: 25)
              : isCurrent
                  ? Icon(LucideIcons.play, color: pal.ink, size: 23)
                  : Text(faNum(index + 1), style: TextStyle(color: pal.muted, fontWeight: FontWeight.w800, fontSize: 17)),
        ),
      ),
    );
  }

  Widget _arioLearning(Dictionary d) {
    final count = arioCurriculum?.stages.length ?? 0;
    final current = _nextArioLesson(count);
    final progress = count == 0 ? 0.0 : (arioCompletedLessons.length / count).clamp(0.0, 1.0).toDouble();
    return _arioPageShell('مسیر یادگیری', edgeFade(child: ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance),
      children: [
        Text('مسیر مرحله‌به‌مرحله', style: TextStyle(color: pal.ink, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(42))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('پیشرفت کلی', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700))),
            Text('${faNum(arioCompletedLessons.length)} / ${faNum(count)}', style: TextStyle(color: pal.muted, fontSize: 12)),
          ]),
          const SizedBox(height: 9),
          ClipRRect(borderRadius: BorderRadius.circular(capR(8)), child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: pal.div, color: pal.sel)),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: count == 0 ? null : () => _openArioLesson(d, current),
            child: Text(arioCompletedLessons.isEmpty ? 'شروع یادگیری' : 'ادامهٔ درس ${faNum(current + 1)}'),
          )),
        ])),
        const SizedBox(height: 18),
        const SizedBox(height: 10),
        _arioCurriculum(d, current),
      ],
    )));
  }

  int _nextArioLesson(int lessonCount) {
    if (lessonCount <= 0) return 0;
    final saved = arioLastLesson.clamp(0, lessonCount - 1).toInt();
    if (!arioCompletedLessons.contains(saved)) return saved;
    return List<int>.generate(lessonCount, (i) => i).firstWhere(
      (i) => !arioCompletedLessons.contains(i),
      orElse: () => lessonCount - 1,
    );
  }

  Widget _arioCurriculum(Dictionary d, int currentLesson) {
    final stages = arioCurriculum?.stages ?? const <ArioStagePlan>[];
    return Column(children: [
      for (var phase = 0; phase < 10; phase++)
        Builder(builder: (context) {
          final phaseStages = stages.where((stage) => stage.phase == phase + 1).toList();
          if (phaseStages.isEmpty) return const SizedBox.shrink();
          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(40))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(phaseStages.first.phaseTitle, style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800, fontSize: 16))),
                Text('مرحله‌های ${faNum(phaseStages.first.level)} تا ${faNum(phaseStages.last.level)}', style: TextStyle(color: pal.muted, fontSize: 11)),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final stage in phaseStages)
                  Builder(builder: (context) {
                    final index = stage.level - 1;
                    final done = arioCompletedLessons.contains(index);
                    final unlocked = index == 0 || arioCompletedLessons.contains(index - 1);
                    final active = index == currentLesson;
                    return Pressable(
                      onTap: unlocked ? () => _openArioLesson(d, index) : null,
                      child: Container(
                        width: 42, height: 42, alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: done ? pal.sel : active ? pal.accent : pal.pillC,
                          borderRadius: BorderRadius.circular(capR(15)),
                          border: Border.all(color: active ? pal.accent : pal.div, width: active ? 2 : 1),
                        ),
                        child: done ? Icon(LucideIcons.check, size: 17, color: pal.bg)
                          : Text(faNum(stage.level), style: TextStyle(color: active ? pal.bg : unlocked ? pal.ink : pal.faint, fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                    );
                  }),
              ]),
            ]),
          );
        }),
    ]);
  }

  Widget _arioAction(String title, String subtitle, IconData icon, VoidCallback onTap, {double radiusHeight = 46}) => Padding(

  String _arioLevelName(int points) {
    final thresholds = <int>[0, 100, 250, 500, 1000, 2000];
    while (thresholds.last <= points) { thresholds.add(thresholds.last * 2); }
    const names = <String>['نوآموز', 'واژه‌جو', 'واژه‌آموز', 'سخن‌دان', 'زبان‌یار', 'واژه‌پرداز', 'سخنور', 'استاد واژه', 'فرزانه', 'خردمند'];
    final index = thresholds.lastIndexWhere((value) => points >= value).clamp(0, thresholds.length - 1).toInt();
    return index < names.length ? names[index] : '${names.last}ٔ ${faNum(index - names.length + 2)}';
  }

  void _buyArioItem(String id, int cost) {
    if (arioGame.coins < cost) { showTopBanner(context, title: 'سکه کافی نیست', message: 'برای خرید این مورد سکهٔ کافی نداری.'); return; }
    final now = DateTime.now().millisecondsSinceEpoch;
    setState(() {
      arioGame.coins -= cost;
      switch (id) {
        case 'heart_refill': arioGame.lives = ArioGamificationState.maxLives; break;
        case 'streak_keeper': arioGame.streakKeepers++; break;
        case 'double_points': arioGame.doublePointsUntil = (arioGame.doublePointsUntil > now ? arioGame.doublePointsUntil : now) + const Duration(hours: 24).inMilliseconds; break;
        case 'profile_frame': arioGame.ownedShopItems.add(id); arioGame.profileFrame = 'royal'; arioGame.profileBackground = 'royal'; break;
        case 'special_avatar': arioGame.ownedShopItems.add(id); arioGame.avatarId = 'special'; break;
        case 'color_theme': arioGame.ownedShopItems.add(id); arioGame.colorTheme = 'sunrise'; break;
      }
    });
    _saveArioProgress();
    showTopBanner(context, title: 'خرید انجام شد', message: 'آیتم با ${faNum(cost)} سکه فعال شد.');
  }

  void _buyResource({required bool life, required bool withCoins}) {
    final cost = withCoins ? 50 : 150;
    if (withCoins ? arioGame.coins < cost : arioGame.points < cost) {
      showTopBanner(context, title: 'موجودی کافی نیست', message: 'برای این کار موجودی کافی نیست.');
      return;
    }
    setState(() {
      if (withCoins) {
        arioGame.coins -= cost;
      } else {
        arioGame.points -= cost;
      }
      if (life) {
        arioGame.lives = (arioGame.lives + 1)
            .clamp(0, ArioGamificationState.maxLives)
            .toInt();
      } else {
        arioGame.refreshEnergy();
        arioGame.energy = (arioGame.energy + 1)
            .clamp(0, ArioGamificationState.maxEnergy)
            .toInt();
        if (arioGame.energy == ArioGamificationState.maxEnergy) {
          arioGame.energyUpdatedAt = DateTime.now().millisecondsSinceEpoch;
        }
      }
    });
    _saveArioProgress();
    showTopBanner(context, title: life ? 'جان بازیابی شد' : 'انرژی بازیابی شد', message: 'یک واحد به موجودی اضافه شد.');
  }

  Widget _arioShop() {
    final items = <({String id, String title, String detail, int cost, IconData icon})>[
      (id: 'heart_refill', title: 'بازیابی جان‌ها', detail: 'جان‌ها را تا پنج پر می‌کند.', cost: 50, icon: LucideIcons.heart),
      (id: 'streak_keeper', title: 'نگه‌دارندهٔ زنجیره', detail: 'یک روز وقفه را بدون شکستن زنجیره جبران می‌کند.', cost: 100, icon: LucideIcons.shield),
      (id: 'double_points', title: 'دوبرابرکنندهٔ امتیاز', detail: 'برای ۲۴ ساعت، امتیازهای دریافتی دو برابر می‌شوند.', cost: 80, icon: LucideIcons.zap),
      (id: 'profile_frame', title: 'قاب نمایه', detail: 'قاب ویژه برای نمایهٔ یادگیری.', cost: 150, icon: LucideIcons.square),
      (id: 'special_avatar', title: 'پیکرک ویژه', detail: 'پیکرک کمیاب آریو را آزاد می‌کند.', cost: 200, icon: LucideIcons.sparkles),
      (id: 'color_theme', title: 'رنگ‌مایهٔ تازه', detail: 'رنگ‌مایهٔ ویژهٔ نمایه و فروشگاه.', cost: 120, icon: LucideIcons.palette),
    ];
    return _arioPageShell('فروشگاه', edgeFade(child: ListView(padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance), children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _arioCosmeticAccent,
          borderRadius: BorderRadius.circular(capR(48)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'دارایی‌های تو',
                    style: TextStyle(color: pal.bg.withValues(alpha: .8), fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  AnimatedSwitcher(
                    duration: Motion.slow,
                    switchInCurve: Motion.spring,
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: child,
                    ),
                    child: Text(
                      '${faNum(arioGame.coins)} سکه',
                      key: ValueKey<int>(arioGame.coins),
                      style: TextStyle(
                        color: pal.bg,
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: Motion.base,
                    switchInCurve: Motion.spring,
                    transitionBuilder: (child, animation) => SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, .18),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                    child: Text(
                      '${faNum(arioGame.points)} امتیاز',
                      key: ValueKey<int>(arioGame.points),
                      style: TextStyle(
                        color: pal.bg.withValues(alpha: .85),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Icon(LucideIcons.shoppingCart, color: pal.bg, size: 34),
          ],
        ),
      ),
      const SizedBox(height: 12), Text('همهٔ آیتم‌ها با بازی و یادگیری به دست می‌آیند؛ خرید پولی وجود ندارد.', style: TextStyle(color: pal.muted, fontSize: 12, height: 1.7)), const SizedBox(height: 18),
      for (final item in items) Builder(builder: (context) { final owned = arioGame.ownedShopItems.contains(item.id); final repeatable = item.id == 'heart_refill' || item.id == 'streak_keeper' || item.id == 'double_points'; final disabled = arioGame.coins < item.cost || (owned && !repeatable) || (item.id == 'heart_refill' && arioGame.lives == ArioGamificationState.maxLives); return Padding(padding: const EdgeInsets.only(bottom: 10), child: Pressable(onTap: disabled ? null : () => _buyArioItem(item.id, item.cost), child: Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(42)), border: Border.all(color: owned ? pal.sel.withValues(alpha: .45) : pal.div)), child: Row(children: [Container(width: 46, height: 46, decoration: BoxDecoration(color: pal.pillC, borderRadius: BorderRadius.circular(capR(40))), child: Icon(item.icon, color: pal.ink, size: 21)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.title, style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800, fontSize: 14)), const SizedBox(height: 4), Text(item.detail, style: TextStyle(color: pal.muted, fontSize: 11.5, height: 1.5))])), const SizedBox(width: 8), Column(children: [Text(owned && !repeatable ? 'دریافت‌شده' : '${faNum(item.cost)} سکه', style: TextStyle(color: disabled ? pal.muted : pal.sel, fontWeight: FontWeight.w800, fontSize: 11)), if (!owned || repeatable) Icon(LucideIcons.arrowLeft, color: disabled ? pal.faint : pal.sel, size: 16)])])))); }),
      const SizedBox(height: 12), Text('خرید جان و انرژی', style: TextStyle(color: pal.ink, fontSize: 17, fontWeight: FontWeight.w800)), const SizedBox(height: 8),
      for (final life in [true, false]) Container(margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(38))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(life ? 'یک جان اضافه' : 'یک واحد انرژی', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800)), const SizedBox(height: 8), Row(children: [Expanded(child: OutlinedButton(onPressed: (life ? arioGame.lives >= 5 : arioGame.energy >= 5) || arioGame.coins < 50 ? null : () => _buyResource(life: life, withCoins: true), child: const Text('۵۰ سکه'))), const SizedBox(width: 8), Expanded(child: OutlinedButton(onPressed: (life ? arioGame.lives >= 5 : arioGame.energy >= 5) || arioGame.points < 150 ? null : () => _buyResource(life: life, withCoins: false), child: const Text('۱۵۰ امتیاز')))])])),
    ])));
  }

  Widget _arioWorkshopAction(String title, IconData icon, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: pal.cardC,
          borderRadius: BorderRadius.circular(capR(70)),
        ),
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: pal.pillC,
                borderRadius: BorderRadius.circular(capR(42)),
              ),
              child: Icon(icon, color: pal.ink, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: pal.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
            ),
            Icon(LucideIcons.arrowLeft, color: pal.muted, size: 18),
          ],
        ),
      ),
    ),
  );

  Widget _arioAction(String title, String subtitle, IconData icon, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Pressable(onTap: onTap, child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
      decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(120))),
      child: Row(textDirection: TextDirection.rtl, children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(color: pal.pillC, borderRadius: BorderRadius.circular(capR(40))), child: Icon(icon, color: pal.ink, size: 20)),
        const SizedBox(width: 13),
        Expanded(child: Text(title, style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700, fontSize: 15))),
        Icon(LucideIcons.arrowLeft, color: pal.muted, size: 18),
      ]),
    )),
  );

  void _openArioPoetryTeaching(Dictionary d) {
    final available = d.entries.where((entry) => entry.hasFa).toList(growable: false);
    final known = available.where((entry) => arioKnownWords.contains(entry.ar)).toList(growable: false);
    final source = known.isNotEmpty ? known : available.take(12).toList(growable: false);
    final terms = source.expand((entry) => entry.fa)
        .map((term) => term.trim())
        .where((term) => term.length > 1)
        .toSet().take(3).toList(growable: false);
    _open(ArioPoetryTeachingPage(
      dictionary: d,
      searchTerms: terms,
      onPoemOpened: () => _recordArioActivity(lessons: 1),
      onOpenEntry: _showEntry,
    ));
  }

  void _openArioProverbTeaching() {
    _open(ArioProverbTeachingPage(
      proverbs: proverbs,
      onFinished: (answers, known) => _recordArioActivity(
        lessons: 1,
        answers: answers,
        correctAnswers: known,
      ),
    ));
  }

  void _openArioLesson(Dictionary d, int lesson) {
    arioGame.refreshEnergy();
    if (arioGame.lives <= 0) {
      showTopBanner(context, title: 'جان کافی نیست', message: 'از فروشگاه جان بگیر.');
      return;
    }
    if (arioGame.energy <= 0) {
      final remaining = DateTime.fromMillisecondsSinceEpoch(arioGame.energyUpdatedAt).add(ArioGamificationState.energyInterval).difference(DateTime.now());
      final minutes = remaining.inMinutes.clamp(1, 60);
      showTopBanner(context, title: 'انرژی تمام شده', message: '${faNum(minutes)} دقیقهٔ دیگر یک واحد انرژی برمی‌گردد.');
      _saveArioProgress();
      return;
    }
    arioGame.spendEnergy();
    _saveArioProgress();
    final stages = arioCurriculum?.stages ?? const <ArioStagePlan>[];
    final stage = stages.firstWhere((item) => item.level == lesson + 1);
    final allWords = d.entries.where((entry) => entry.hasFa).toList();
    final byWord = {for (final entry in allWords) entry.ar: entry};
    final words = stage.entryIds.map((word) => byWord[word]).whereType<Entry>().toList(growable: false);
    if (words.isEmpty) return;
    final unit = stage.units.first;
    final lessonPlan = unit.lessons.first;
    final practice = lessonPlan.sections.firstWhere((section) => section.type == 'practice');
    setState(() => arioLastLesson = lesson);
    _saveArioProgress();
    var lessonNoMistakes = false;
    _open(ArioLessonPage(
      lesson: stage.level,
      stageTitle: stage.title,
      unitTitle: unit.title,
      words: words,
      exercisePool: allWords,
      exercises: practice.exercises,
      onAnswer: (correct) {
        late final ({bool life, bool energy}) reward;
        setState(() { reward = arioGame.recordAnswer(correct); });
        _saveArioProgress();
        if (reward.life || reward.energy) {
          AppHaptics.reward();
          showTopBanner(context, title: 'پاداش زنجیرهٔ پاسخ', message: reward.life && reward.energy ? 'یک جان و یک انرژی به دست آوردی.' : reward.life ? 'یک جان به دست آوردی.' : 'یک انرژی به دست آوردی.');
        } else if (!correct && arioGame.lives == 0) {
          showTopBanner(context, title: 'جان‌ها تمام شد', message: 'مرحله متوقف شد؛ می‌توانی از فروشگاه جان بخری.');
        }
        return arioGame.lives > 0;
      },
      onResult: (reviewed, missed) async {
        lessonNoMistakes = missed.isEmpty;
        setState(() {
          arioReviewWords.removeAll(reviewed.difference(missed));
          arioReviewWords.addAll(missed);
          arioLab.ensureWords(reviewed);
          for (final word in reviewed.difference(missed)) { arioLab.rateWord(word, ArioReviewRating.good); }
          for (final word in missed) { arioLab.rateWord(word, ArioReviewRating.again); }
          arioGame.recordActivity(
            DateTime.now(),
            answers: reviewed.length,
            correctAnswers: reviewed.difference(missed).length,
          );
          arioGame.refreshAchievements(
            knownWords: arioKnownWords.length,
            completedLessons: arioCompletedLessons.length + arioCompletedWritingLessons.length,
          );
        });
        await _saveArioProgress();
      },
      onComplete: () async {
        final pointsBefore = arioGame.points, coinsBefore = arioGame.coins;
        setState(() {
          arioCompletedLessons.add(lesson);
          arioKnownWords.addAll(words.map((e) => e.ar));
          arioLab.ensureWords(words.map((e) => e.ar));
          arioGame.recordActivity(DateTime.now(), lessons: 1);
          arioGame.awardLesson(noMistakes: lessonNoMistakes);
          arioGame.refreshAchievements(knownWords: arioKnownWords.length, completedLessons: arioCompletedLessons.length);
        });
        _showArioReward('پاداش درس', pointsBefore, coinsBefore, levelUp: true);
        await _saveArioProgress();
      },
    ));
  }

  void _openArioWordReview(Dictionary d) {
    final pool = d.entries.where((entry) => entry.hasFa).toList(growable: false);
    final byWord = {for (final entry in pool) entry.ar: entry};
    final words = arioReviewWords.map((word) => byWord[word]).whereType<Entry>().toList(growable: false);
    if (words.isEmpty) return;
    _open(ArioLessonPage(
      lesson: 0,
      stageTitle: 'مرور آموخته‌ها',
      unitTitle: 'واژه‌های نیازمند مرور',
      words: words,
      exercisePool: pool,
      exercises: const <ArioExercisePlan>[],
      onResult: (reviewed, missed) async {
        final pointsBefore = arioGame.points, coinsBefore = arioGame.coins;
        setState(() {
          arioGame.awardReview();
          arioReviewWords.removeAll(reviewed.difference(missed));
          arioReviewWords.addAll(missed);
          arioLab.ensureWords(reviewed);
          for (final word in reviewed.difference(missed)) { arioLab.rateWord(word, ArioReviewRating.good); }
          for (final word in missed) { arioLab.rateWord(word, ArioReviewRating.again); }
          arioGame.recordActivity(
            DateTime.now(),
            answers: reviewed.length,
            correctAnswers: reviewed.difference(missed).length,
          );
          arioGame.refreshAchievements(
            knownWords: arioKnownWords.length,
            completedLessons: arioCompletedLessons.length + arioCompletedWritingLessons.length,
          );
        });
        _showArioReward('پاداش مرور', pointsBefore, coinsBefore);
        await _saveArioProgress();
      },
      onComplete: () async {},
    ));
  }

  Future<void> _completeArioWritingLesson(String lessonId, Set<String> reviewed, Set<String> missed) async {
    final pointsBefore = arioGame.points, coinsBefore = arioGame.coins;
    setState(() {
      arioCompletedWritingLessons.add(lessonId);
      arioGame.recordActivity(
        DateTime.now(),
        lessons: 1,
        answers: reviewed.length,
        correctAnswers: reviewed.difference(missed).length,
      );
      arioGame.awardLesson(noMistakes: missed.isEmpty);
      arioGame.refreshAchievements(
        knownWords: arioKnownWords.length,
        completedLessons: arioCompletedLessons.length + arioCompletedWritingLessons.length,
      );
      final due = DateTime.now().millisecondsSinceEpoch;
      for (final id in reviewed) {
        if (missed.contains(id)) {
          arioWritingReviewDue[id] = due;
        } else {
          arioWritingReviewDue.remove(id);
        }
      }
    });
    _showArioReward('پاداش درس', pointsBefore, coinsBefore, levelUp: true);
    await _saveArioProgress();
  }

  Future<void> _completeArioWritingReview(Set<String> reviewed, Set<String> missed) async {
    final pointsBefore = arioGame.points, coinsBefore = arioGame.coins;
    setState(() {
      for (final id in reviewed) {
        if (missed.contains(id)) {
          arioWritingReviewDue[id] = DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch;
        } else {
          arioWritingReviewDue.remove(id);
        }
      }
      arioGame.recordActivity(
        DateTime.now(),
        answers: reviewed.length,
        correctAnswers: reviewed.difference(missed).length,
      );
      arioGame.awardReview();
      arioGame.refreshAchievements(
        knownWords: arioKnownWords.length,
        completedLessons: arioCompletedLessons.length + arioCompletedWritingLessons.length,
      );
    });
    _showArioReward('پاداش مرور', pointsBefore, coinsBefore);
    await _saveArioProgress();
  }

  void _openArioWriting() {
    final courses = arioCurriculum?.writingCourses ?? const <ArioWritingCoursePlan>[];
    _open(ArioWritingPage(
      courses: courses,
      completedLessonIds: arioCompletedWritingLessons,
      reviewDue: arioWritingReviewDue,
      onLessonCompleted: _completeArioWritingLesson,
      onReviewCompleted: _completeArioWritingReview,
      backgroundColor: pal.bg,
      cardColor: pal.cardC,
      pillColor: pal.pillC,
      textColor: pal.ink,
      mutedColor: pal.muted,
      selectedColor: pal.sel,
      accentColor: pal.accent,
      dividerColor: pal.div,
    ));
  }

  IconData _arioAvatarIcon(String id) => switch (id) {
    'special' => LucideIcons.sparkles,
    'explorer' => LucideIcons.compass,
    'scholar' => LucideIcons.award,
    'writer' => LucideIcons.pencil,
    'thinker' => LucideIcons.sparkles,
    _ => LucideIcons.bookmark,
  };

  Color _arioAvatarColor(int tone) => switch (tone) {
    1 => pal.accent,
    2 => pal.ink,
    3 => pal.muted,
    _ => pal.sel,
  };

  Widget _arioMissionItem(ArioDailyMission mission) => LayoutBuilder(
    builder: (context, constraints) => Pressable(
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: pal.pillC,
          borderRadius: BorderRadius.circular(capR(constraints.maxWidth)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(mission.title, style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700, fontSize: 12.5))),
            Text('${faNum(mission.progress)} / ${faNum(mission.target)}', style: TextStyle(color: mission.complete ? pal.sel : pal.muted, fontSize: 11, fontWeight: FontWeight.w700)),
            if (mission.complete) ...[
              const SizedBox(width: 5),
              Icon(LucideIcons.check, color: pal.sel, size: 15),
            ],
          ]),
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(16), child: LinearProgressIndicator(
            value: mission.fraction,
            minHeight: 6,
            backgroundColor: pal.div,
            color: mission.complete ? pal.sel : pal.accent,
          )),
        ]),
      ),
    ),
  );

  Widget _arioTopics(Dictionary d) {
    const labels = <String, String>{
      'health': 'سلامت',
      'work': 'کار و پیشه',
      'money': 'اقتصاد و پول',
      'edu': 'آموزش و دانش',
      'lang': 'زبان و بیان',
      'home': 'خانه و خانواده',
      'nature': 'طبیعت',
      'faith': 'باور و آیین',
      'state': 'جامعه و حکومت',
      'mind': 'ذهن و احساس',
      'time': 'زمان',
      'travel': 'سفر و حرکت',
    };
    final ids = categories.cats.keys.toList()..sort();
    final topics = <(String, String)>[
      for (final id in ids) (id, labels[id] ?? id),
      (Categories.generalId, 'واژه‌های همگانی'),
    ];
    return _arioPageShell('گروه‌بندی موضوعی', edgeFade(child: ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance),
      children: [
        for (final topic in topics)
          Builder(builder: (context) {
            final words = categories.inCategory(d, topic.$1).where((entry) => entry.hasFa).toList(growable: false);
            final learned = words.where((entry) => arioKnownWords.contains(entry.ar)).length;
            if (words.isEmpty) return const SizedBox.shrink();
            return _arioAction(
              topic.$2,
              '${faNum(words.length)} واژه · ${faNum(learned)} آموخته‌شده',
              LucideIcons.folderOpen,
              () => _open(_arioPractice(
                d,
                sourceEntries: words,
                title: 'تمرین · ${topic.$2}',
                topicPractice: true,
              )),
            );
          }),
      ],
    )));
  }

  Widget _arioAvatarPicker() => _arioPageShell('شخصی‌سازی پیکرک', edgeFade(child: ListView(
    padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance),
    children: [
      const SizedBox(height: 16),
      for (final item in <(String, String)>[
        ('reader', 'خواننده'),
        ('explorer', 'کاوشگر'),
        ('scholar', 'دانش‌پژوه'),
        ('writer', 'نویسنده'),
        ('thinker', 'اندیشمند'),
        if (arioGame.ownedShopItems.contains('special_avatar')) ('special', 'پیکرک ویژه'),
      ])
        Pressable(onTap: () {
          setState(() => arioGame.setAvatar(item.$1, arioGame.avatarTone));
          _saveArioProgress();
        }, child: Container(
          margin: const EdgeInsets.only(bottom: 9),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: arioGame.avatarId == item.$1 ? pal.pillC : pal.cardC,
            borderRadius: BorderRadius.circular(capR(38)),
            border: Border.all(color: arioGame.avatarId == item.$1 ? pal.sel : pal.div),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 23,
              backgroundColor: _arioAvatarColor(arioGame.avatarTone),
              child: Icon(_arioAvatarIcon(item.$1), color: pal.bg, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(item.$2, style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700))),
            if (arioGame.avatarId == item.$1) Icon(LucideIcons.check, color: pal.sel, size: 18),
          ]),
        )),
      const SizedBox(height: 10),
      Text('رنگ پیکرک', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Row(children: [
        for (var tone = 0; tone < 4; tone++)
          Expanded(child: Pressable(onTap: () {
            setState(() => arioGame.setAvatar(arioGame.avatarId, tone));
            _saveArioProgress();
          }, child: Container(
            height: 48,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: _arioAvatarColor(tone),
              borderRadius: BorderRadius.circular(capR(42)),
              border: Border.all(color: arioGame.avatarTone == tone ? pal.ink : pal.div, width: arioGame.avatarTone == tone ? 2 : 1),
            ),
            child: arioGame.avatarTone == tone ? Icon(LucideIcons.check, color: pal.bg) : null,
          ))),
      ]),
    ],
  )));

  Widget _arioActivities(Dictionary d) {
    final today = DateTime.now();
    final entries = d.entries.where((entry) => entry.hasFa).toList(growable: false);
    return _arioPageShell('فعالیت‌ها', edgeFade(child: ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance),
      children: [
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) => Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: pal.cardC,
              borderRadius: BorderRadius.circular(capR(constraints.maxWidth)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('مأموریت روزانه', style: TextStyle(color: pal.ink, fontSize: 16, fontWeight: FontWeight.w800))),
              Text('امروز', style: TextStyle(color: pal.muted, fontSize: 11.5)),
            ]),
            const SizedBox(height: 10),
            for (final mission in arioGame.dailyMissions(today)) _arioMissionItem(mission),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text('روزهای پیاپی', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700))),
              Text('${faNum(arioGame.streakOn(today))} روز · ${faNum(arioGame.completedDailyMissionsFor(today))} از ۳ مأموریت', style: TextStyle(color: pal.muted, fontSize: 11, fontWeight: FontWeight.w700)),
            ]),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        _statCard('درس‌های تکمیل‌شده', arioCompletedLessons.length),
        _statCard('واژه‌های آموخته‌شده', arioKnownWords.length),
        _statCard('تمرین‌های انجام‌شده', arioQuizIndex),
        const SizedBox(height: 8),
        _arioAction('نبرد شبح', 'در ۳۰ ثانیه با بهترین اجرای قبلی خودت رقابت کن؛ کاملاً بدون کلید ورودنت', LucideIcons.target, () => _openArioGhostBattle(entries)),
        _arioAction('رویدادهای بدون کلید ورودنت', 'رویدادهای هفتگی با پیشرفت ذخیره‌شده روی دستگاه', LucideIcons.calendar, () => _open(_arioEvents())),
      ],
    )));
  }

  void _showDailyWordSheet(Dictionary d, Entry entry) {
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: const AnimationStyle(
        curve: Motion.bouncy,
        reverseCurve: Motion.snappy,
        duration: Motion.slow,
        reverseDuration: Motion.base,
      ),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .28),
      builder: (sheetContext) {
        final bottomInset = MediaQuery.viewPaddingOf(sheetContext).bottom;
        return PopupSheetFrame(child: LiquidGlass(
          radius: capR(120),
          tint: pal.cardC.withValues(alpha: 0.12),
          child: SafeArea(
            top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset > 0 ? bottomInset : 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(capR(120)),
              child: Material(
                color: Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 5,
                          decoration: BoxDecoration(
                            color: pal.faint.withValues(alpha: .55),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text('واژهٔ امروز', textAlign: TextAlign.center,
                        style: TextStyle(color: pal.muted, fontSize: 12, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Flexible(child: Text(entry.ar, textAlign: TextAlign.center,
                          style: TextStyle(color: pal.ink, fontSize: 32, fontWeight: FontWeight.w900))),
                        ArioWordAudioButton(wordId: entry.ar, enabled: settings.soundEnabled, color: pal.sel),
                      ]),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: pal.cardC,
                          borderRadius: BorderRadius.circular(capR(76)),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('معنی و برابر فارسی', style: TextStyle(color: pal.muted, fontSize: 12)),
                          const SizedBox(height: 7),
                          Text(entry.fa.join('، '), textDirection: TextDirection.rtl,
                            style: TextStyle(color: pal.ink, fontSize: 17, height: 1.8, fontWeight: FontWeight.w700)),
                          if (entry.concept.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(entry.concept, textDirection: TextDirection.rtl,
                              style: TextStyle(color: pal.muted, fontSize: 12.5, height: 1.8)),
                          ],
                        ]),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: pal.sel,
                          foregroundColor: pal.bg,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(capR(58))),
                        ),
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              _open(_arioPractice(
                                d,
                                initialEntry: entry,
                                title: 'تمرین واژهٔ امروز',
                              ));
                            }
                          });
                        },
                        child: const Row(
                          textDirection: TextDirection.rtl,
                          children: [
                            Expanded(child: Text('شروع تمرین این واژه')),
                            SizedBox(width: 8),
                            Icon(LucideIcons.arrowLeft, size: 18),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          ),
        ));
      },
    );
  }

  Widget _arioWorkshop(Dictionary d) {
    return _arioPageShell('کارگاه', edgeFade(child: ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance),
      children: [
        const SizedBox(height: 16),
        Builder(builder: (context) {
          final daily = dailyWordFor(d.entries, DateTime.now());
          return Pressable(
            onTap: daily == null ? null : () => _showDailyWordSheet(d, daily),
            child: Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: pal.cardC,
                borderRadius: BorderRadius.circular(capR(92)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(textDirection: TextDirection.rtl, children: [
                  Icon(LucideIcons.calendar, color: pal.ink, size: 19),
                  const SizedBox(width: 8),
                  Expanded(child: Text('واژهٔ امروز', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800, fontSize: 15))),
                  Text('روزانه', style: TextStyle(color: pal.muted, fontSize: 11)),
                ]),
                const SizedBox(height: 9),
                if (daily == null)
                  Text('واژه‌ای برای تمرین پیدا نشد.', style: TextStyle(color: pal.muted, fontSize: 12))
                else
                  Row(textDirection: TextDirection.rtl, children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(daily.ar, style: TextStyle(color: pal.ink, fontSize: 18, fontWeight: FontWeight.w800)),
                      ArioWordAudioButton(wordId: daily.ar, enabled: settings.soundEnabled, color: pal.sel),
                    ])),
                    Icon(LucideIcons.arrowLeft, color: pal.muted, size: 19),
                  ]),
              ]),
            ),
          );
        }),
        const SizedBox(height: 12),
        _arioWorkshopAction('آموزش شعر', LucideIcons.notebookPen, () => _openArioPoetryTeaching(d)),
        _arioWorkshopAction('آموزش پندواژه', LucideIcons.messageSquare, _openArioProverbTeaching),
        const SizedBox(height: 10),
        _arioWorkshopAction('تمرین آزاد واژگان', LucideIcons.repeat, () => _openArioLabQuiz(d)),
        _arioWorkshopAction('مرور هوشمند', LucideIcons.clock, () => _openArioLabReview(d)),
        _arioWorkshopAction('آزمون ترکیبی', LucideIcons.shuffle, () => _openArioLabQuiz(d, mixed: true)),
        const SizedBox(height: 6),
        Text('ابزارهای آموزشی', style: TextStyle(color: pal.ink, fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 9),
        _arioWorkshopAction('فلش‌کارت واژگان', LucideIcons.layers, () => _openArioLabFlashcards(d)),
        _arioWorkshopAction('کاوشگر واژگان', LucideIcons.search, () => _openArioLabExplorer(d)),
        const SizedBox(height: 6),
        Text('تمرین‌های تکمیلی', style: TextStyle(color: pal.ink, fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 9),
        _arioWorkshopAction('گروه‌بندی موضوعی', LucideIcons.folderOpen, () => _open(_arioTopics(d))),
        _arioWorkshopAction('مرور آموخته‌ها', LucideIcons.notebookPen, () => _open(_arioReview(d))),
        if (arioReviewWords.isNotEmpty)
          _arioWorkshopAction('مرور واژه‌های دشوار', LucideIcons.refreshCw, () => _openArioWordReview(d)),
        _arioWorkshopAction('فارسی‌نویسی و ادبیات', LucideIcons.notebookPen, _openArioWriting),
      ],
    )));
  }

  List<Entry> _arioLabDictionary(Dictionary d) =>
      d.entries.where((entry) => entry.hasFa).toList(growable: false);

  List<Entry> _arioLabReviewEntries(Dictionary d) {
    final ids = {...arioKnownWords, ...arioReviewWords, ...arioLab.cards.keys};
    return d.entries.where((entry) => entry.hasFa && ids.contains(entry.ar)).toList(growable: false);
  }

  void _openArioLabQuiz(Dictionary d, {bool mixed = false}) {
    _open(ArioLabQuizPage(
      entries: _arioLabDictionary(d),
      title: mixed ? 'آزمون ترکیبی' : 'تمرین آزاد واژگان',
      mixedChallenge: mixed,
      onAnswered: _recordArioLabAnswer,
      onFinished: _completeArioLabQuiz,
      backgroundColor: pal.bg,
      cardColor: pal.cardC,
      pillColor: pal.pillC,
      textColor: pal.ink,
      mutedColor: pal.muted,
      selectedColor: pal.sel,
      accentColor: pal.accent,
      dividerColor: pal.div,
      soundEnabled: settings.soundEnabled,
    ));
  }

  void _recordArioLabAnswer(Entry entry, bool correct) {
    AppHaptics.answer(correct);
    setState(() {
      arioLab.ensureWords([entry.ar]);
      if (correct) {
        arioKnownWords.add(entry.ar);
        arioReviewWords.remove(entry.ar);
        arioLab.rateWord(entry.ar, ArioReviewRating.good);
      } else {
        arioReviewWords.add(entry.ar);
        arioLab.rateWord(entry.ar, ArioReviewRating.again);
      }
      arioGame.recordActivity(
        DateTime.now(),
        answers: 1,
        correctAnswers: correct ? 1 : 0,
      );
      arioGame.refreshAchievements(
        knownWords: arioKnownWords.length,
        completedLessons: arioCompletedLessons.length + arioCompletedWritingLessons.length,
      );
    });
    _saveArioProgress();
  }

  Future<void> _completeArioLabQuiz(int answers, int correct, bool mixed) async {
    setState(() => arioLab.recordQuiz(answers: answers, correct: correct, mixed: mixed));
    await _saveArioProgress();
  }

  Future<void> _rateArioLabWord(
    String wordId,
    ArioReviewRating rating, {
    bool flashcard = false,
  }) async {
    setState(() {
      arioLab.ensureWords([wordId]);
      arioLab.rateWord(wordId, rating);
      if (rating == ArioReviewRating.again || rating == ArioReviewRating.hard) {
        arioReviewWords.add(wordId);
      } else {
        arioReviewWords.remove(wordId);
        arioKnownWords.add(wordId);
      }
      if (flashcard) arioLab.recordFlashcardReview();
      arioGame.recordActivity(
        DateTime.now(),
        answers: 1,
        correctAnswers: rating == ArioReviewRating.good || rating == ArioReviewRating.easy ? 1 : 0,
      );
      arioGame.refreshAchievements(
        knownWords: arioKnownWords.length,
        completedLessons: arioCompletedLessons.length + arioCompletedWritingLessons.length,
      );
    });
    await _saveArioProgress();
  }

  void _openArioLabReview(Dictionary d) {
    _open(ArioLabReviewPage(
      entries: _arioLabReviewEntries(d),
      reviewState: arioLab,
      onRated: (wordId, rating) => _rateArioLabWord(wordId, rating),
      onFinished: () { final pointsBefore = arioGame.points, coinsBefore = arioGame.coins; setState(() => arioGame.awardReview()); _showArioReward('پاداش مرور', pointsBefore, coinsBefore); _saveArioProgress(); },
      backgroundColor: pal.bg,
      cardColor: pal.cardC,
      textColor: pal.ink,
      mutedColor: pal.muted,
      selectedColor: pal.sel,
      accentColor: pal.accent,
      dividerColor: pal.div,
      soundEnabled: settings.soundEnabled,
    ));
  }

  void _openArioLabFlashcards(Dictionary d) {
    _open(ArioLabFlashcardsPage(
      entries: _arioLabDictionary(d),
      onRated: (wordId, rating) => _rateArioLabWord(wordId, rating, flashcard: true),
      onFinished: () { final pointsBefore = arioGame.points, coinsBefore = arioGame.coins; setState(() => arioGame.awardReview()); _showArioReward('پاداش مرور', pointsBefore, coinsBefore); _saveArioProgress(); },
      backgroundColor: pal.bg,
      cardColor: pal.cardC,
      textColor: pal.ink,
      mutedColor: pal.muted,
      selectedColor: pal.sel,
      accentColor: pal.accent,
      dividerColor: pal.div,
      soundEnabled: settings.soundEnabled,
    ));
  }

  void _recordArioLabExplorerSearch() {
    setState(() => arioLab.recordExplorerSearch());
    _saveArioProgress();
  }

  void _openArioLabExplorer(Dictionary d) {
    _open(ArioLabExplorerPage(
      entries: _arioLabDictionary(d),
      onSearch: _recordArioLabExplorerSearch,
      backgroundColor: pal.bg,
      cardColor: pal.cardC,
      textColor: pal.ink,
      mutedColor: pal.muted,
      selectedColor: pal.sel,
      dividerColor: pal.div,
      soundEnabled: settings.soundEnabled,
    ));
  }

  Widget _arioAchievementItem(ArioAchievement achievement) {
    final unlocked = arioGame.unlockedAchievements.contains(achievement.id);
    return Pressable(
      onTap: () => showTopBanner(
        context,
        title: achievement.title,
        message: achievement.description,
      ),
      child: ClipPath(
        clipper: const _NinetyPercentRoundClipper(),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          color: pal.cardC,
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              Icon(
                unlocked ? LucideIcons.award : LucideIcons.lock,
                color: unlocked ? pal.sel : pal.muted,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  achievement.title,
                  textAlign: TextAlign.right,
                  style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700),
                ),
              ),
              if (unlocked)
                Text(
                  'دریافت‌شده',
                  style: TextStyle(
                    color: pal.sel,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _arioEvents() {
    final event = arioGame.offlineEvent();
    return _arioPageShell('رویدادهای بدون کلید ورودنت', edgeFade(child: ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance),
      children: [
        Pressable(
          onTap: () => showTopBanner(context, title: event.title, message: event.description),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(42))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(LucideIcons.calendar, color: pal.sel, size: 26),
              const SizedBox(height: 10),
              Text('رویداد هفتگی · ${event.title}', style: TextStyle(color: pal.ink, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Text(event.metricLabel, style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700))),
                Text('${faNum(event.progress)} / ${faNum(event.target)}', style: TextStyle(color: pal.sel, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 8),
              ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(value: event.fraction, minHeight: 8, backgroundColor: pal.div, color: pal.sel)),
            ]),
          ),
        ),
      ],
    )));
  }

  Widget _arioPractice(
    Dictionary d, {
    List<Entry>? sourceEntries,
    Entry? initialEntry,
    String title = 'تمرین واژه‌ها',
    bool topicPractice = false,
  }) {
    final available = sourceEntries ?? d.entries.where((e) => e.hasFa).toList();
    final words = initialEntry == null
        ? available
        : [initialEntry, ...available.where((entry) => entry.ar != initialEntry.ar)];
    if (words.isEmpty) return _arioPageShell('تمرین', const SizedBox.shrink());
    final index = initialEntry == null ? arioQuizIndex % words.length : 0;
    final current = words[index];
    final options = <String>{current.fa.first};
    final distractors = words
        .where((entry) => entry.ar != current.ar && entry.fa.isNotEmpty)
        .toList()
      ..shuffle();
    for (final candidate in distractors) {
      options.add(candidate.fa.first);
      if (options.length >= 4) break;
    }
    final shuffledOptions = options.toList()..shuffle();
    return _arioPageShell(title, edgeFade(child: ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 30 + kNavClearance),
      children: [
        Text('تمرین ${faNum(arioQuizIndex + 1)}', style: TextStyle(color: pal.muted, fontSize: 13)),
        const SizedBox(height: 18),
        AnswerCelebration(
          trigger: arioAnswerCorrect == true ? arioQuizIndex + 1 : 0,
          streak: arioCorrectStreak,
          accent: pal.accent, secondary: pal.sel, foreground: pal.ink, surface: pal.bg,
          child: Container(padding: const EdgeInsets.all(26), decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(120))), child: Column(children: [
          Text('برابر فارسی این واژه کدام است؟', style: TextStyle(color: pal.muted, fontSize: 14)),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(child: Text(current.ar, style: TextStyle(color: pal.ink, fontSize: 34, fontWeight: FontWeight.w800))),
            ArioWordAudioButton(wordId: current.ar, enabled: settings.soundEnabled, color: pal.sel),
          ]),
        ]))),
        const SizedBox(height: 16),
        for (final choice in shuffledOptions)
          Padding(padding: const EdgeInsets.only(bottom: 9), child: Pressable(onTap: arioSelectedAnswer == null ? () {
            final correct = current.fa.contains(choice);
            AppHaptics.answer(correct);
            setState(() {
              arioSelectedAnswer = choice;
              arioAnswerCorrect = correct;
              arioCorrectStreak = correct ? arioCorrectStreak + 1 : 0;
              arioLab.ensureWords([current.ar]);
              if (correct) { arioKnownWords.add(current.ar); arioReviewWords.remove(current.ar); arioLab.rateWord(current.ar, ArioReviewRating.good); }
              else { arioReviewWords.add(current.ar); arioLab.rateWord(current.ar, ArioReviewRating.again); }
            });
            _recordArioActivity(
              answers: 1,
              correctAnswers: correct ? 1 : 0,
              topicAnswers: topicPractice ? 1 : 0,
            );
          } : null, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
            decoration: BoxDecoration(color: arioSelectedAnswer == choice && arioAnswerCorrect == true ? pal.sel : pal.cardC, borderRadius: BorderRadius.circular(capR(42)), border: Border.all(color: arioSelectedAnswer == choice && arioAnswerCorrect != true ? pal.accent : pal.div)),
            child: Text(choice, style: TextStyle(color: arioSelectedAnswer == choice ? (arioAnswerCorrect == true ? pal.bg : pal.accent) : pal.ink, fontWeight: FontWeight.w600)),
          ))),
        if (arioSelectedAnswer != null) ...[
          const SizedBox(height: 8),
          Text(arioAnswerCorrect == true ? 'درست است؛ آفرین!' : 'پاسخ درست: ${current.fa.join('، ')}', style: TextStyle(color: arioAnswerCorrect == true ? pal.sel : pal.accent, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          FilledButton(onPressed: () { setState(() { arioQuizIndex++; arioSelectedAnswer = null; arioAnswerCorrect = null; }); _saveArioProgress(); }, child: const Text('سؤال بعدی')),
        ],
      ],
    )));
  }

  Widget _arioReview(Dictionary d) {
    final words = d.entries.where((e) => e.hasFa && arioKnownWords.contains(e.ar)).toList();
    final difficult = d.entries.where((e) => e.hasFa && arioReviewWords.contains(e.ar)).toList();
    return _arioPageShell('مرور آموخته‌ها', edgeFade(child: ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance),
      children: [
        if (difficult.isNotEmpty) ...[
          _arioAction('مرور واژه‌های دشوار', '${faNum(difficult.length)} واژه در صف مرور', LucideIcons.refreshCw, () => _openArioWordReview(d)),
          const SizedBox(height: 12),
        ],
        if (words.isEmpty && difficult.isEmpty)
          Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(LucideIcons.notebookPen, size: 38, color: pal.muted),
            const SizedBox(height: 12),
            Text('هنوز واژه‌ای برای مرور نداری', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700)),
          ])))
        else if (words.isNotEmpty) ...[
          Text('واژه‌های آموخته‌شده', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          _pairList(words, bottomPad: 12, singleLine: true),
        ],
      ],
    )));
  }

  // The former word catalogue tab is now the learner profile.


  Widget _arioProfile(Dictionary d) {
    final words = d.entries.where((e) => e.hasFa).length;
    final completed = arioCompletedLessons.length;
    final week = arioGame.weeklySummary();
    final month = arioGame.monthlySummary();
    const achievements = ArioGamificationState.achievements;

    Widget profileSurface(Widget child, {EdgeInsets padding = EdgeInsets.zero}) =>
        ClipPath(
          clipper: const _NinetyPercentRoundClipper(),
          child: Container(
            padding: padding,
            color: pal.cardC,
            child: child,
          ),
        );

    Widget profileStat(String title, int value) => SizedBox(
      height: 76,
      child: profileSurface(
        Row(
          textDirection: TextDirection.rtl,
          children: [
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.right,
                style: TextStyle(color: pal.muted, fontSize: 12.5, height: 1.5),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              faNum(value),
              style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800, fontSize: 19),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      ),
    );

    Widget profileGrid(List<Widget> items) => LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 9,
          children: [
            for (final item in items) SizedBox(width: itemWidth, child: item),
          ],
        );
      },
    );

    Widget sectionTitle(String title) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 9),
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(
          title,
          textDirection: TextDirection.rtl,
          style: TextStyle(color: pal.ink, fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
    );

    final profileMetrics = <Widget>[
      profileStat('امتیاز', arioGame.points),
      profileStat('سکه', arioGame.coins),
      profileStat('جان', arioGame.lives),
      profileStat('انرژی', arioGame.energy),
      profileStat('درس‌های گذرانده‌شده', completed),
      profileStat('واژه‌های آموخته‌شده', arioKnownWords.length),
      profileStat('درصد پیشرفت', completed),
      profileStat('واژه‌های پایگاه آموزشی', words),
      profileStat('رکورد پاسخ درست متوالی', arioBestStreak),
      profileStat('زنجیره روزانه', arioGame.streakOn(DateTime.now())),
      profileStat('بهترین زنجیره', arioGame.bestStreak),
      profileStat('رکورد نبرد شبح', arioGame.bestBattleScore),
    ];

    final weeklyMetrics = <Widget>[
      profileStat('روزهای فعال', week.activeDays),
      profileStat('درس‌های تکمیل‌شده', week.lessons),
      profileStat('تمرین‌های پاسخ‌داده‌شده', week.answers),
      profileStat('پاسخ‌های درست', week.correctAnswers),
      profileStat('تمرین‌های موضوعی', week.topicAnswers),
      profileStat('تعداد نبردهای شبح', week.battleAttempts),
    ];

    final monthlyMetrics = <Widget>[
      profileStat('روزهای فعال', month.activeDays),
      profileStat('درس‌های تکمیل‌شده', month.lessons),
      profileStat('تمرین‌های پاسخ‌داده‌شده', month.answers),
      profileStat('پاسخ‌های درست', month.correctAnswers),
      profileStat('تمرین‌های موضوعی', month.topicAnswers),
      profileStat('تعداد نبردهای شبح', month.battleAttempts),
    ];

    final achievementCapsules = achievements.map((achievement) {
      final unlocked = arioGame.unlockedAchievements.contains(achievement.id);
      return Pressable(
        onTap: () => showTopBanner(
          context,
          title: achievement.title,
          message: achievement.description,
        ),
        child: profileSurface(
          Row(
            textDirection: TextDirection.rtl,
            children: [
              Icon(
                unlocked ? LucideIcons.award : LucideIcons.lock,
                color: unlocked ? pal.sel : pal.muted,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  achievement.title,
                  textAlign: TextAlign.right,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: pal.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13),
        ),
      );
    }).toList(growable: false);

    final levelThresholds = <int>[0, 100, 250, 500, 1000, 2000];
    while (levelThresholds.last <= arioGame.points) { levelThresholds.add(levelThresholds.last * 2); }
    final levelIndex = levelThresholds.lastIndexWhere((value) => arioGame.points >= value).clamp(0, levelThresholds.length - 1).toInt();
    final nextLevel = levelIndex + 1 < levelThresholds.length ? levelThresholds[levelIndex + 1] : null;
    final levelStart = levelThresholds[levelIndex];
    final levelProgress = nextLevel == null ? 1.0 : ((arioGame.points - levelStart) / (nextLevel - levelStart)).clamp(0.0, 1.0).toDouble();
    return _arioPageShell('profile', edgeFade(child: ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance),
      children: [
        Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: _arioCosmeticAccent, borderRadius: BorderRadius.circular(capR(46))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(_arioLevelName(arioGame.points), style: TextStyle(color: pal.bg, fontSize: 18, fontWeight: FontWeight.w900))), Text('${faNum(arioGame.points)} امتیاز', style: TextStyle(color: pal.bg, fontWeight: FontWeight.w800))]),
          const SizedBox(height: 10), ClipRRect(borderRadius: BorderRadius.circular(capR(12)), child: LinearProgressIndicator(value: levelProgress, minHeight: 8, backgroundColor: pal.bg.withValues(alpha: .22), color: pal.bg)),
          const SizedBox(height: 6), Text(nextLevel == null ? 'بالاترین سطح' : '${faNum(nextLevel - arioGame.points)} امتیاز تا سطح بعد', style: TextStyle(color: pal.bg.withValues(alpha: .85), fontSize: 11.5)),
        ])),
        const SizedBox(height: 12),
        ClipPath(
          clipper: const _NinetyPercentRoundClipper(),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: arioGame.profileBackground == 'royal' ? Color.lerp(pal.cardC, _arioCosmeticAccent, .12) : pal.cardC,
              border: Border.all(color: arioGame.profileFrame == 'royal' ? _arioCosmeticAccent : pal.div, width: arioGame.profileFrame == 'royal' ? 2.5 : 1),
            ),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundColor: _arioAvatarColor(arioGame.avatarTone),
                  child: Icon(_arioAvatarIcon(arioGame.avatarId), color: pal.bg, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        accountUser?['displayName']?.toString() ?? 'نمایهٔ یادگیری',
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(color: pal.ink, fontSize: 19, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'پیکرک مشترک سورن و آریو',
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(color: pal.muted, fontSize: 12.5),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'اطلاعات فقط روی همین دستگاه نگهداری می‌شوند.',
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(color: pal.muted, fontSize: 11.5, height: 1.6),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        sectionTitle('اطلاعات نمایه'),
        profileGrid(profileMetrics),
        sectionTitle('گزارش هفتگی'),
        profileGrid(weeklyMetrics),
        sectionTitle('گزارش ماهانه'),
        profileGrid(monthlyMetrics),
        sectionTitle('دستاوردها'),
        profileGrid(achievementCapsules),
      ],
    )));
  }

  Widget _arioSettings() {
    Widget sectionTitle(String title) => Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Text(
        title,
        style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800, fontSize: 15),
      ),
    );

    Widget actionButton(String label, VoidCallback? onPressed) => Pressable(
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: pal.pillC,
          foregroundColor: pal.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(capR(42)),
          ),
        ),
        onPressed: onPressed,
        child: Text(label),
      ),
    );

    return _arioPageShell('پیکربندی', edgeFade(child: ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 28 + kNavClearance),
      children: [
        sectionTitle('پوستهٔ برنامه'),
        capsuleGroup<String>(
          options: const [('light', 'روشن'), ('dark', 'تیره')],
          value: settings.theme,
          onChanged: (v) async {
            if (settings.theme == v) return;
            setState(() => settings.theme = v);
            await _persistSettings();
          },
        ),
        const SizedBox(height: 20),
        sectionTitle('بازخورد'),
        _toggleRow(
          title: 'بازخورد لمسی',
          subtitle: 'هماهنگ با لمس، انتخاب، پاسخ‌ها و پاداش‌ها؛ در کنار تنظیم دستگاه',
          value: settings.hapticsEnabled,
          onChanged: (value) async {
            setState(() => settings.hapticsEnabled = value);
            await _persistSettings();
          },
        ),
        const SizedBox(height: 12),
        sectionTitle('صدا'),
        _toggleRow(
          title: 'صدای واژه‌ها و تمرین‌ها',
          subtitle: 'پخش تلفظ واژه‌ها و فعال‌بودن تمرین شنیداری',
          value: settings.soundEnabled,
          onChanged: (value) async {
            setState(() => settings.soundEnabled = value);
            await _persistSettings();
            if (!value) await SharedFiles.stopWordAudio();
          },
        ),
        const SizedBox(height: 20),
        sectionTitle('اندازهٔ نوشته‌ها'),
        capsuleGroup<String>(
          options: const [
            ('small', 'کوچک'),
            ('normal', 'معمولی'),
            ('large', 'بزرگ'),
          ],
          value: settings.textSize,
          onChanged: (v) async {
            if (settings.textSize == v) return;
            setState(() => settings.textSize = v);
            await _persistSettings();
          },
        ),
        const SizedBox(height: 24),
        sectionTitle('حساب مشترک سورن و آریو'),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: pal.cardC,
            borderRadius: BorderRadius.circular(capR(42)),
            border: Border.all(color: pal.div),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (accountUser != null)
                Text(
                  accountUser?['email']?.toString() ??
                      accountUser?['username']?.toString() ??
                      'حساب متصل است',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(color: pal.muted, fontSize: 12.5),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (accountUser != null)
                    actionButton(
                      accountUser?['passwordSetupRequired'] == true
                          ? 'تنظیم گذرواژه'
                          : 'تغییر گذرواژه',
                      accountBusy
                          ? null
                          : () => _showAccountDialog(
                                initialMode: accountUser?['passwordSetupRequired'] == true
                                    ? 'reset'
                                    : 'changePassword',
                              ),
                    ),
                  if (accountUser != null)
                    actionButton('خروج', accountBusy ? null : _logoutAccount),
                ],
              ),
            ],
          ),
        ),
      ],
    )));
  }

  Widget _statCard(String title, int value) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
    decoration: BoxDecoration(color: pal.cardC, borderRadius: BorderRadius.circular(capR(42))),
    child: Row(children: [Expanded(child: Text(title, style: TextStyle(color: pal.ink))), Text(faNum(value), style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800, fontSize: 18))]),
  );

  Widget _pageShell(String title, Widget body, {bool back = false}) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ScrollAwarePageShell(
        headerHeight: 56,
        header: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
          child: Row(
            children: [
              if (back) ...[const BackIconButton(), const SizedBox(width: 4)],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        body: body,
      ),
    );
  }
}

/// The one back button everywhere: a Lucide arrow with press
/// feedback. Material's BackButton needs the Material icons font,
/// which this app does not bundle (uses-material-design is false).
class BackIconButton extends StatelessWidget {
  const BackIconButton({super.key});
  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => Navigator.of(context).maybePop(),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Icon(LucideIcons.arrowLeft, color: pal.ink, size: 24),
      ),
    );
  }
}

/// Plain sub-page scaffold: a transparent, right-aligned title row
/// without a background strip or rectangle beneath the tab title.
Widget subScaffold(String title, Widget body, {bool backOnLeft = false}) {
  return Scaffold(
    backgroundColor: pal.bg,
    body: SafeArea(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            Expanded(
              child: ScrollAwarePageShell(
                headerHeight: 58,
                header: SizedBox(
                  height: 58,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      children: [
                        if (!backOnLeft) const BackIconButton(),
                        if (!backOnLeft) const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            title,
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: pal.ink,
                            ),
                          ),
                        ),
                        if (backOnLeft) const SizedBox(width: 2),
                        if (backOnLeft) const BackIconButton(),
                      ],
                    ),
                  ),
                ),
                body: body,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ================= Word collection =================

class LexiconPage extends StatefulWidget {
  final Dictionary dict;
  final void Function(Entry) onTapEntry;
  const LexiconPage({super.key, required this.dict, required this.onTapEntry});
  @override
  State<LexiconPage> createState() => _LexiconPageState();
}

class _LexiconPageState extends State<LexiconPage> {
  // Fixed row heights make letter offsets computable, so the alphabet
  // rail jumps exactly (like a phone contacts app) instead of hunting
  // for section widgets that may not be built yet.
  static const double _headerH = 40;
  static const double _rowH = 51;

  static const List<String> _alphabet = <String>[
    'ا', 'ب', 'پ', 'ت', 'ث', 'ج', 'چ', 'ح',
    'خ', 'د', 'ذ', 'ر', 'ز', 'ژ', 'س', 'ش',
    'ص', 'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق',
    'ک', 'گ', 'ل', 'م', 'ن', 'و', 'ه', 'ی',
  ];

  late final List<String> _letters;
  late final Map<String, double> _offsets;
  late final List<Object> _items; // String = letter header, Entry = row
  final ScrollController _scroll = ScrollController();
  String? _railLetter;

  @override
  void initState() {
    super.initState();
    _letters = _alphabet;
    _offsets = {};
    _items = [];

    final grouped = <String, List<Entry>>{
      for (final letter in _letters) letter: <Entry>[],
    };

    for (final entry in widget.dict.entries) {
      final normalized = entry.ar
          .trim()
          .replaceAll('ي', 'ی')
          .replaceAll('ك', 'ک')
          .replaceAll(RegExp(r'^[آأإٱ]'), 'ا');

      if (normalized.isEmpty) continue;

      final letter = normalized.substring(0, 1);
      grouped[letter]?.add(entry);
    }

    var offset = 0.0;

    for (final letter in _letters) {
      final section = grouped[letter]!
        ..sort((a, b) => a.ar.compareTo(b.ar));

      _offsets[letter] = offset;
      _items.add(letter);
      offset += _headerH;

      for (final entry in section) {
        _items.add(entry);
        offset += _rowH;
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _jumpTo(String letter, {bool animate = true}) {
    final off = _offsets[letter];
    if (off == null || !_scroll.hasClients) return;
    final target = off.clamp(0.0, _scroll.position.maxScrollExtent);
    if (animate) {
      _scroll.animateTo(
        target,
        duration: Motion.slow,
        curve: Motion.curve,
      );
    } else {
      _scroll.jumpTo(target);
    }
  }

  void _railAt(double dy, double height, {bool animate = false}) {
    if (_letters.isEmpty || height <= 0) return;
    final slot = height / _letters.length;
    var idx = (dy / slot).floor().clamp(0, _letters.length - 1);
    final letter = _letters[idx];
    if (letter != _railLetter) {
      _railLetter = letter;
      _jumpTo(letter, animate: animate);
    }
  }

  @override
  Widget build(BuildContext context) {
    return subScaffold(
      'گنجینهٔ واژه‌ها',
      Row(
        children: [
          // Alphabet rail — first in the RTL row, so it sits on the RIGHT.
          SizedBox(
            width: 30,
            child: LayoutBuilder(
              builder: (context, c) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _railAt(
                    d.localPosition.dy,
                    c.maxHeight,
                    animate: true,
                  ),
                  onVerticalDragStart: (d) =>
                      _railAt(d.localPosition.dy, c.maxHeight),
                  onVerticalDragUpdate: (d) =>
                      _railAt(d.localPosition.dy, c.maxHeight),
                  onVerticalDragEnd: (_) => _railLetter = null,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final l in _letters)
                        Text(
                          l,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: pal.muted,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: edgeFade(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(6, 4, 18, 24),
                itemCount: _items.length,
                itemBuilder: (_, i) {
                  final it = _items[i];
                  if (it is String) {
                    return SizedBox(
                      height: _headerH,
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            it,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: pal.accent,
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  final e = it as Entry;
                  return SizedBox(
                    height: _rowH,
                    child: Column(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => widget.onTapEntry(e),
                            child: Row(
                              textDirection: TextDirection.rtl,
                              children: [
                                Text(
                                  e.ar,
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15.5,
                                    color: pal.ink,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    e.fa.join('، '),
                                    textDirection: TextDirection.rtl,
                                    textAlign: TextAlign.left,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: pal.muted,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  LucideIcons.chevronRight,
                                  size: 13,
                                  color: pal.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        Divider(
                          height: 1,
                          color: pal.ink.withValues(alpha: .07),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ================= Writing correction =================
class CorrectorPage extends StatefulWidget {
  final Dictionary dict;
  const CorrectorPage({super.key, required this.dict});
  @override
  State<CorrectorPage> createState() => _CorrectorPageState();
}

class _CorrectorPageState extends State<CorrectorPage> {
  final _ctrl = TextEditingController();
  String _out = '';
  Map<String, int> _learnedPairs = const {};

  @override
  void initState() {
    super.initState();
    _loadLearningModel();
  }

  Future<void> _loadLearningModel() async {
    final learned = await SharedFiles.readJson('learned.json');
    if (learned == null) return;
    final model = <String, int>{};
    for (final key in ['pairs', 'sharedPairs']) {
      final values = learned[key];
      if (values is Map) {
        for (final entry in values.entries) {
          final count = entry.value;
          if (count is num) {
            model[entry.key.toString()] =
                (model[entry.key.toString()] ?? 0) + count.toInt();
          }
        }
      }
    }
    if (!mounted) return;
    setState(() => _learnedPairs = model);
    if (_ctrl.text.isNotEmpty) _run(_ctrl.text);
  }

  void _run(String v) {
    setState(
      () => _out = correctText(
        v,
        dictionary: widget.dict.map,
        replaceArabic: true,
        learnedPairs: _learnedPairs,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return subScaffold(
      'درست‌نویسی',
      edgeFade(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'متن بنویسید تا با همان سازوکاری که در صفحه‌کلید سورن کار می‌کند، درست شود:',
              style: TextStyle(color: pal.muted, height: 1.8),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _ctrl,
              onChanged: _run,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'مثلاً: میخام عالیترین کتابها رو به همه افراد بدم، سوال دارم',
                filled: true,
                fillColor: pal.cardC,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(capR(56)),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: pal.pillC,
                borderRadius: BorderRadius.circular(capR(54)),
              ),
              child: AnimatedSwitcher(
                duration: Motion.fast,
                transitionBuilder: enterTransition,
                child: SizedBox(
                  key: ValueKey(_out),
                  width: double.infinity,
                  child: Text(
                    _out.isEmpty ? '…' : _out,
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(fontSize: 17.5, height: 1.8),
                  ),
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: Motion.base,
              transitionBuilder: enterTransition,
              child: _out.isEmpty
                  ? const SizedBox.shrink(key: ValueKey('no-copy'))
                  : Column(
                      key: ValueKey(_out),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: pal.sel,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(capR(50)),
                              ),
                            ),
                            onPressed: () =>
                                Clipboard.setData(ClipboardData(text: _out)),
                            child: const Text('کپی متن درست‌شده'),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}


// ================= Ario literature lessons =================

class ArioPoetryTeachingPage extends StatelessWidget {
  final Dictionary dictionary;
  final List<String> searchTerms;
  final VoidCallback onPoemOpened;
  final ValueChanged<Entry> onOpenEntry;

  const ArioPoetryTeachingPage({
    super.key,
    required this.dictionary,
    required this.searchTerms,
    required this.onPoemOpened,
    required this.onOpenEntry,
  });

  void _openPoem(BuildContext context, Map<String, dynamic> poem) {
    final full = (poem['FullUrl'] ?? poem['fullUrl'] ?? '')
        .toString().replaceFirst(RegExp(r'^/'), '');
    if (full.isEmpty) return;
    onPoemOpened();
    Navigator.of(context).push(_softRoute(GanjoorPoemPage(
      title: poem['Title']?.toString() ?? poem['title']?.toString() ?? 'شعر',
      path: 'poets/$full.json',
      dictionary: dictionary,
      onOpenEntry: onOpenEntry,
      backOnLeft: true,
    )));
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Row(children: [
                Expanded(child: Text('آموزش شعر', style: TextStyle(color: pal.ink, fontSize: 19, fontWeight: FontWeight.w800))),
                Pressable(onTap: () => Navigator.of(context).pop(), child: Icon(LucideIcons.arrowLeft, color: pal.ink, size: 22)),
              ]),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: GanjoorData.searchPoemsForTerms(searchTerms),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return Center(child: CircularProgressIndicator(color: pal.sel));
                  }
                  if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          'فعلاً شعری برای این واژه‌ها پیدا نشد. برای دریافت شعرها، اتصال به کلید ورودنت یا بستهٔ بدون کلید ورودنت گنجور لازم است.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: pal.muted, height: 1.8),
                        ),
                      ),
                    );
                  }
                  final poems = snapshot.data!;
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(22, 8, 22, 28 + kNavClearance),
                    itemCount: poems.length,
                    itemBuilder: (context, index) {
                      final poem = poems[index];
                      final title = poem['Title']?.toString() ?? poem['title']?.toString() ?? 'شعر';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Pressable(
                          onTap: () => _openPoem(context, poem),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 72),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: pal.cardC,
                              borderRadius: BorderRadius.circular(capR(72)),
                            ),
                            child: Row(children: [
                              Expanded(child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800, fontSize: 14)),
                                ],
                              )),
                              Icon(LucideIcons.arrowLeft, color: pal.muted, size: 18),
                            ]),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ArioProverbTeachingPage extends StatefulWidget {
  final List<(String, String)> proverbs;
  final void Function(int answers, int known) onFinished;

  const ArioProverbTeachingPage({
    super.key,
    required this.proverbs,
    required this.onFinished,
  });

  @override
  State<ArioProverbTeachingPage> createState() => _ArioProverbTeachingPageState();
}

class _ArioProverbTeachingPageState extends State<ArioProverbTeachingPage> {
  int _index = 0;
  int _known = 0;
  int _review = 0;
  bool _revealed = false;
  bool _finished = false;

  void _answer(bool known) {
    if (known) {
      _known++;
    } else {
      _review++;
    }
    if (_index + 1 < widget.proverbs.length) {
      setState(() {
        _index++;
        _revealed = false;
      });
    } else {
      setState(() => _finished = true);
      widget.onFinished(widget.proverbs.length, _known);
    }
  }

  Widget _action(String label, VoidCallback onTap, {bool primary = false}) =>
      Expanded(
        child: SizedBox(
          height: 52,
          child: Pressable(
            onTap: onTap,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primary ? pal.sel : pal.pillC,
                borderRadius: BorderRadius.circular(capR(52)),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: primary ? pal.bg : pal.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final empty = widget.proverbs.isEmpty;
    final current = empty ? ('', '') : widget.proverbs[_index];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: pal.bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
            child: Column(
              children: [
                Row(children: [
                  Expanded(child: Text('آموزش پندواژه', style: TextStyle(color: pal.ink, fontSize: 19, fontWeight: FontWeight.w800))),
                  Pressable(onTap: () => Navigator.of(context).pop(), child: Icon(LucideIcons.arrowLeft, color: pal.ink, size: 22)),
                ]),
                const SizedBox(height: 12),
                if (!empty && !_finished)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(capR(8)),
                    child: LinearProgressIndicator(
                      value: (_index + 1) / widget.proverbs.length,
                      minHeight: 6,
                      backgroundColor: pal.div,
                      color: pal.accent,
                    ),
                  ),
                const SizedBox(height: 18),
                Expanded(
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: Motion.base,
                      switchInCurve: Motion.spring,
                      switchOutCurve: Motion.snappy,
                      transitionBuilder: (child, animation) => SlideTransition(
                        position: Tween<Offset>(begin: const Offset(.08, 0), end: Offset.zero).animate(animation),
                        child: ScaleTransition(
                          scale: Tween<double>(begin: .97, end: 1).animate(animation),
                          child: child,
                        ),
                      ),
                      child: Container(
                        key: ValueKey('proverb-$_index-$_finished-$empty'),
                        width: double.infinity,
                        height: 240,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: pal.cardC,
                          borderRadius: BorderRadius.circular(capR(240)),
                        ),
                        child: SingleChildScrollView(
                          child: empty
                            ? Text('دادهٔ پندواژه در دسترس نیست.', textAlign: TextAlign.center, style: TextStyle(color: pal.muted, height: 1.8))
                            : _finished
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(LucideIcons.check, color: pal.sel, size: 32),
                                      const SizedBox(height: 12),
                                      Text('این دور به پایان رسید', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w800, fontSize: 17)),
                                      const SizedBox(height: 8),
                                      Text(
                                        '${faNum(_known)} پندواژه را بلدی و ${faNum(_review)} مورد را نیازمند مرور تشخیص دادی.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: pal.muted, height: 1.8),
                                      ),
                                    ],
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text('پندواژهٔ ${faNum(_index + 1)} از ${faNum(widget.proverbs.length)}', style: TextStyle(color: pal.muted, fontSize: 11.5, fontWeight: FontWeight.w700)),
                                      const SizedBox(height: 18),
                                      Text(current.$1, textAlign: TextAlign.center, style: TextStyle(color: pal.ink, fontSize: 20, height: 1.8, fontWeight: FontWeight.w800)),
                                      if (_revealed) ...[
                                        const SizedBox(height: 14),
                                        Divider(color: pal.div),
                                        const SizedBox(height: 10),
                                        Text(current.$2, textAlign: TextAlign.center, style: TextStyle(color: pal.muted, fontSize: 14, height: 1.9)),
                                      ],
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (empty || _finished)
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: Pressable(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: pal.pillC, borderRadius: BorderRadius.circular(capR(52))),
                        child: Text('بازگشت به کارگاه', style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  )
                else if (!_revealed)
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: Pressable(
                      onTap: () => setState(() => _revealed = true),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: pal.sel, borderRadius: BorderRadius.circular(capR(52))),
                        child: Text('نمایش معنی', style: TextStyle(color: pal.bg, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  )
                else
                  Row(children: [
                    _action('بلدم', () => _answer(true), primary: true),
                    const SizedBox(width: 10),
                    _action('نیاز به مرور', () => _answer(false)),
                  ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ================= Zero-width non-joiner =================
class NimeFaselePage extends StatelessWidget {
  const NimeFaselePage({super.key});
  @override
  Widget build(BuildContext context) {
    const items = <(String, String)>[
      (
        'میان پیشوند و فعل',
        'می‌خوام، نمی‌دونم، می‌رود — میان «می/نمی» و بنِ فعل نیم‌فاصله است.',
      ),
      (
        'پسوندهای «تر» و «ترین»',
        'عالی‌ترین، گرم‌تر، بزرگ‌ترین — به‌جز پنج واژهٔ چسبیده: بهتر، کمتر، بیشتر، مهتر، کهتر.',
      ),
      (
        '«ها»ی جمع',
        'کتاب‌ها، واژه‌ها، کتابها هم اگر چسبیده نوشتن شود صفحه‌کلید آن را کتاب‌ها می‌کند.',
      ),
      (
        'پایان فعل‌های گذشتهٔ نقلی',
        'رفته‌ام، آمده‌ام، خوابیده‌اید — پسوندهای ام، ای، ایم، اید، اند پس از «ه» با نیم‌فاصله می‌آیند.',
      ),
      (
        'ضمیرهای چسبان پس از «ه» و «ی»',
        'خانه‌اش، کشتی‌شان، صفحه‌ام — این پسوندها هم نیم‌فاصله می‌خواهند.',
      ),
      (
        'ترکیب‌های «شده» و پیشوند «بی»',
        'گم‌شده، ترجمه‌شده، بی‌نهایت، بی‌آبرو.',
      ),
      (
        'همزهٔ اضافه (ٔ)',
        'همهٔ افراد، خانهٔ من، صفحهٔ نخست — پس از واژه‌های پایان‌یافته به «ه»، نشانهٔ اضافه «ٔ» است، نه «ی».',
      ),
      ('فاصله و نشانه‌ها', 'پیش از «،» و «.» و «؟» فاصله نمی‌آید: سلام، خوبی؟'),
    ];
    return subScaffold(
      'نیم‌فاصله',
      edgeFade(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'صفحه‌کلید سورن همهٔ این قاعده‌ها را هنگام نوشتن، خودکار رعایت می‌کند.',
              style: TextStyle(color: pal.muted, height: 1.8),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < items.length; i++)
              Enter(
                index: i,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 13),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: pal.pillC,
                    borderRadius: BorderRadius.circular(capR(54)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items[i].$1,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        items[i].$2,
                        style: const TextStyle(
                          color: Color(0xFF5C5546),
                          height: 1.9,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ================= Proverbs =================
class PandvazhePage extends StatefulWidget {
  final List<(String, String)> proverbs;
  final Dictionary dict;
  final ValueChanged<Entry> onOpenEntry;
  final Set<String> liked;
  final Set<String> favorites;
  final Future<void> Function(String) onToggleLike;
  final Future<void> Function(String) onToggleFav;

  const PandvazhePage({
    super.key,
    required this.proverbs,
    required this.dict,
    required this.onOpenEntry,
    required this.liked,
    required this.favorites,
    required this.onToggleLike,
    required this.onToggleFav,
  });



  @override
  State<PandvazhePage> createState() => _PandvazhePageState();
}

class _PandvazhePageState extends State<PandvazhePage> {
  late final Set<String> _liked = {...widget.liked};
  late final Set<String> _faved = {...widget.favorites};

  void _toggleLike(String title) {
    final key = 'proverb:$title';
    final current = _liked.contains(key) || _liked.contains(title);
    setState(() {
      current ? _liked.remove(key) : _liked.add(key);
      _liked.remove(title);
    });
    widget.onToggleLike(key);
  }

  void _toggleFav(String title) {
    final key = 'proverb:$title';
    final current = _faved.contains(key) || _faved.contains(title);
    setState(() {
      current ? _faved.remove(key) : _faved.add(key);
      _faved.remove(title);
    });
    widget.onToggleFav(key);
  }

  /// Like + bookmark side by side, outline only — the same widget
  /// word rows use (round 3).
  Widget _actions(String title) {
    final key = 'proverb:$title';
    return LikeBookmarkButtons(
      liked: _liked.contains(key) || _liked.contains(title),
      bookmarked: _faved.contains(key) || _faved.contains(title),
      onToggleLike: () => _toggleLike(title),
      onToggleBookmark: () => _toggleFav(title),
    );
  }

  /// Proverb detail card: EXACTLY the word card (round 3) — the
  /// shared DetailSheet, same size, shape and options.
  void _proverbSheet(BuildContext context, String title, String meaning) {
    final card = ShareCardData(
      title: title,
      lines: [meaning],
      caption: 'ضرب‌المثل فارسی',
    );
    final tokens = normalizeLetters('$title $meaning')
        .split(RegExp('[\\s\u060c,.\u061f!\u061b:()\u00ab\u00bb]+'))
        .where((word) => word.length > 1)
        .where((word) => !const {
              '\u0627\u0632', '\u0628\u0647', '\u062f\u0631', '\u06a9\u0647', '\u0648', '\u0631\u0627', '\u0628\u0627', '\u0627\u06cc\u0646', '\u0622\u0646',
              '\u0647\u0631', '\u0647\u0645', '\u062a\u0627', '\u0645\u06cc', '\u0627\u0633\u062a', '\u0628\u0631\u0627\u06cc', '\u0628\u0631', '\u06cc\u06a9',
            }.contains(word))
        .toSet();
    final relatedEntries = widget.dict.entries.where((entry) {
      final terms = <String>[entry.ar, ...entry.fa]
          .expand((term) => normalizeLetters(term)
              .split(RegExp('[\\\\s\u060c,.\u061f!\u061b:()\u00ab\u00bb]+')));
      return terms.any(tokens.contains);
    }).take(8).toList();
    final relatedWords = relatedEntries
        .expand((entry) => entry.fa)
        .where((word) => word.trim().isNotEmpty)
        .take(2)
        .toList();
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: const AnimationStyle(
        curve: Motion.bouncy,
        reverseCurve: Motion.snappy,
        duration: Motion.slow,
        reverseDuration: Motion.base,
      ),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(capR(58))),
      ),
      builder: (sheetContext) => PopupSheetFrame(child: (LiquidGlass(
        radius: capR(56),
        tint: pal.cardC.withValues(alpha: 0.12),
        child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * .92,
        ),
        child: SingleChildScrollView(
          child: DetailSheet(
            card: card,
            initialLiked: _liked.contains('proverb:$title') || _liked.contains(title),
            initialBookmarked: _faved.contains('proverb:$title') || _faved.contains(title),
            onToggleLike: () async => _toggleLike(title),
            onToggleBookmark: () async => _toggleFav(title),
            relatedEntries: relatedEntries,
            relatedPersianWords: [title, ...relatedWords],
            relatedPoemTitle: 'شعرهای مرتبط با این پندواژه',
            onOpenRelatedEntry: (entry) {
              Navigator.of(sheetContext).pop();
              widget.onOpenEntry(entry);
            },
          ),
        ),
      )
      ))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return subScaffold(
      'پندواژه — ضرب‌المثل‌های فارسی',
      edgeFade(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
          children: [
            for (var i = 0; i < widget.proverbs.length; i++)
              Enter(
                index: i,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Pressable(
                    onTap: () => _proverbSheet(
                      context,
                      widget.proverbs[i].$1,
                      widget.proverbs[i].$2,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(capR(54)),
                      child: LiquidGlass(
                        radius: capR(54),
                        refraction: 2.2,
                        tint: pal.pillC.withValues(alpha: 0.16),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                          decoration: BoxDecoration(
                            color: pal.pillC.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(capR(54)),
                            border: Border.all(
                              color: pal.div.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Text(
                                  widget.proverbs[i].$1,
                                  textAlign: TextAlign.right,
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    color: pal.ink,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 19,
                                  ),
                                ),
                              ),
                              _actions(widget.proverbs[i].$1),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              widget.proverbs[i].$2,
                              textAlign: TextAlign.start,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                color: pal.muted,
                                height: 1.9,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ================= New words =================
/// New words of the platform's LATEST update — not the keyboard-learned
/// history (that meaning moved out). The update's new entries are recorded
/// at import time (fresh_words.json); if an update predates that recording,
/// the page diffs the live dictionary against the bundled asset instead.
class FreshPage extends StatefulWidget {
  final Dictionary dict;
  final VoidCallback onWordOfDay;
  const FreshPage({super.key, required this.dict, required this.onWordOfDay});
  @override
  State<FreshPage> createState() => _FreshPageState();
}

class _FreshPageState extends State<FreshPage> {
  List<Entry>? _fresh;
  int _freshVersion = 0;

  @override
  void initState() {
    super.initState();
    _loadFresh();
  }

  Future<void> _loadFresh() async {
    final j = await SharedFiles.readJson('fresh_words.json');
    var words = <String>[];
    var version = 0;
    if (j != null && j['words'] is List) {
      words = (j['words'] as List).map((e) => e.toString()).toList();
      version = (j['version'] as num?)?.toInt() ?? 0;
    } else {
      // No import record yet (or an update imported before the recording
      // existed): diff the live dictionary against the bundled asset.
      try {
        final raw = await rootBundle.loadString('assets/db/dataset.json');
        final bundled = jsonDecode(raw) as Map<String, dynamic>;
        final bundledArs = ((bundled['entries'] as List).map(
          (e) => (e as Map)['ar'].toString(),
        )).toSet();
        final live = await Dictionary.load();
        words = live.entries
            .where((e) => !bundledArs.contains(e.ar))
            .map((e) => e.ar)
            .toList();
        version = live.version;
      } catch (_) {}
    }
    final byAr = {for (final e in widget.dict.entries) e.ar: e};
    final items = [
      for (final w in words)
        if (byAr[w] != null) byAr[w]!,
    ];
    if (mounted) {
      setState(() {
        _fresh = items;
        _freshVersion = version;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final fresh = _fresh;
    return subScaffold(
      'واژه‌های تازه',
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              child: Pressable(
                onTap: widget.onWordOfDay,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 17),
                  decoration: BoxDecoration(
                    color: pal.pillC,
                    borderRadius: BorderRadius.circular(capR(54)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.star, size: 20, color: pal.ink),
                      const SizedBox(width: 9),
                      Text(
                        'واژهٔ روز',
                        style: TextStyle(fontSize: 15, color: pal.ink),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: fresh == null
                  ? const Center(child: CircularProgressIndicator())
                  : fresh.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(30),
                        child: Text(
                          'واژهٔ تازه‌ای هنوز نیست.\nبا به‌روزرسانی پایگاه واژه‌ها، واژه‌های تازهٔ آن به‌روزرسانی اینجا می‌آیند.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: pal.muted, height: 1.9),
                        ),
                      ),
                    )
                  : edgeFade(
                      child: ListView.separated(
                        padding: const EdgeInsets.only(top: 6, bottom: 24),
                        itemCount: fresh.length + 1,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: pal.div),
                        itemBuilder: (_, i) {
                          if (i == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                _freshVersion > 0
                                    ? 'واژه‌های تازه در به‌روزرسانیِ نسخهٔ ${faNum(_freshVersion)} — ${faNum(fresh.length)} واژه'
                                    : 'واژه‌های تازه — ${faNum(fresh.length)} واژه',
                                style: TextStyle(
                                  color: pal.muted,
                                  fontSize: 13,
                                ),
                              ),
                            );
                          }
                          final e = fresh[i - 1];
                          return Enter(
                            index: i,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Text(
                                    e.ar,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 17.5,
                                      color: pal.ink,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      e.hasFa
                                          ? e.fa.join('، ')
                                          : 'برابر فارسی ثبت نشده',
                                      style: TextStyle(
                                        color: e.hasFa ? pal.muted : pal.faint,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ================= Persian etymology =================

class _RootInfoCard extends StatelessWidget {
  final String word;
  const _RootInfoCard({required this.word});

  @override
  Widget build(BuildContext context) {
    final base = PersianRoots.baseOf(word);
    final isInflected = base != PersianRoots.normalize(word);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: pal.cardC,
        borderRadius: BorderRadius.circular(capR(54)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('بن‌واژهٔ فارسی',
              textAlign: TextAlign.right,
              style: TextStyle(color: pal.muted, fontSize: 12.5,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(base,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: TextStyle(color: pal.ink, fontSize: 19,
                  fontWeight: FontWeight.w700, height: 1.6)),
          const SizedBox(height: 5),
          Text(
            isInflected
                ? 'این بن‌واژه از ساخت صرفی واژه به‌دست آمده و یک پیشنهاد ساختاری است.'
                : 'این واژه در دادهٔ فعلی به‌صورت پایه ثبت شده است.',
            textAlign: TextAlign.right,
            style: TextStyle(color: pal.faint, fontSize: 10.5, height: 1.7),
          ),
          Text('بن‌واژه با خاستگاه تاریخی یا ریشه‌شناسی تطبیقی یکسان نیست.',
              textAlign: TextAlign.right,
              style: TextStyle(color: pal.faint, fontSize: 10.5, height: 1.7)),
        ],
      ),
    );
  }
}

class EtymologyPage extends StatefulWidget {
  final Dictionary dict;
  final String? initialWord;
  final Set<String>? liked;
  final Set<String>? favorites;
  final Future<void> Function(String)? onToggleLike;
  final Future<void> Function(String)? onToggleBookmark;
  const EtymologyPage({
    super.key,
    required this.dict,
    this.initialWord,
    this.liked,
    this.favorites,
    this.onToggleLike,
    this.onToggleBookmark,
  });
  @override
  State<EtymologyPage> createState() => _EtymologyPageState();
}

class _EtymologyPageState extends State<EtymologyPage> {
  final _ctrl = TextEditingController();
  late final List<PersianLexeme> _rows = PersianRoots.index(widget.dict);
  String _query = '';

  @override
  void initState() {
    super.initState();
    final initial = widget.initialWord?.trim() ?? '';
    if (initial.isNotEmpty) {
      _ctrl.text = initial;
      _query = PersianRoots.normalize(initial);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _showLexeme(PersianLexeme row) {
    final related = PersianRoots.sameBase(_rows, row.word);
    final key = 'root:${row.word}';
    final lines = <String>[
      'بن‌واژه: ${row.base}',
      '${faNum(row.sourceCount)} پیوند به مدخل‌های واژگان',
      if (related.length > 1)
        'واژه‌های هم‌بن: ${related.map((item) => item.word).join('، ')}',
      'این بن‌واژه از ساخت صرفی واژه به‌دست آمده و لزوماً خاستگاه تاریخی آن نیست.',
    ];
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: const AnimationStyle(
        curve: Motion.bouncy,
        reverseCurve: Motion.snappy,
        duration: Motion.slow,
        reverseDuration: Motion.base,
      ),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => PopupSheetFrame(child: (LiquidGlass(
        radius: capR(56),
        tint: pal.cardC.withValues(alpha: 0.12),
        child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * .92,
        ),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .9,
        minChildSize: .55,
        maxChildSize: .96,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          physics: const ClampingScrollPhysics(),
          child: DetailSheet(
            card: ShareCardData(
              title: row.word,
              lines: lines,
              caption: 'ریشه‌شناسی فارسی · بن‌واژهٔ ساختاری',
            ),
            initialLiked: widget.liked?.contains(key) ?? false,
            initialBookmarked: widget.favorites?.contains(key) ?? false,
            onToggleLike: () async {
              final callback = widget.onToggleLike;
              if (callback != null) await callback(key);
            },
            onToggleBookmark: () async {
              final callback = widget.onToggleBookmark;
              if (callback != null) await callback(key);
            },
          ),
        ),
      )
      ))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matches = PersianRoots.search(_rows, _query);
    return subScaffold(
      'ریشه‌شناسی فارسی',
      Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LiquidGlass(
                radius: capR(54),
                refraction: 2.2,
                tint: pal.cardC.withValues(alpha: 0.12),
                child: TextField(
                  controller: _ctrl,
                  onChanged: (value) => setState(
                  () => _query = PersianRoots.normalize(value),
                ),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                decoration: InputDecoration(
                  hintText: 'یک واژهٔ فارسی جست‌وجو کنید',
                  prefixIcon: Icon(LucideIcons.search, color: pal.muted, size: 22),
                  filled: false,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(capR(54)),
                    borderSide: BorderSide.none,
                  ),
                ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                sliver: SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${faNum(matches.length)} واژهٔ فارسی',
                      textAlign: TextAlign.right,
                      style: TextStyle(color: pal.muted, fontSize: 12),
                    ),
                  ),
                ),
              ),
              if (matches.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        'واژه‌ای در برابرهای فارسی پیدا نشد.',
                        textAlign: TextAlign.right,
                        style: TextStyle(color: pal.muted, height: 1.8),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) {
                        final row = matches[i];
                        return Column(
                          children: [
                            Enter(
                              index: i,
                              child: Pressable(
                                onTap: () => _showLexeme(row),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                    horizontal: 4,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        row.word,
                                        textDirection: TextDirection.rtl,
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          color: pal.ink,
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'بن‌واژه: ${row.base}',
                                        textDirection: TextDirection.rtl,
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          color: pal.sel,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (i < matches.length - 1)
                              Divider(height: 1, color: pal.div),
                          ],
                        );
                      },
                      childCount: matches.length,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ================= Poetry library =================

/// Ganjoor static corpus for reading and the official API for full-text
/// poem search and the book catalogue.
class GanjoorData {
  static const _base =
      'https://cdn.jsdelivr.net/gh/ganjoor/ganjoor-data@main/';
  static const _apiBase = 'https://api.ganjoor.net';
  static Future<Map<String, int>>? _statsFuture;
  static const int fallbackPoemCount = 139417;
  static const Map<String, int> fallbackStats = {
    'poets': 246,
    'books': 0,
    'poems': fallbackPoemCount,
    'people': 662,
    'locations': 200,
    'literaryDevices': 17,
    'literaryConcepts': 1261,
    'literaryTags': 2987,
  };
  static final Map<String, Future<List<Map<String, dynamic>>>> _poemSearchCache = {};

  static String _cacheName(String path) =>
      'ganjoor_${base64Url.encode(utf8.encode(path))}.json';

  static Future<Map<String, dynamic>> json(String path) async {
    try {
      final packed = await GanjoorPack.readJson(path);
      if (packed != null) return packed;
    } catch (_) {
      // A missing or damaged pack entry must not break the online fallback.
    }
    final cached = await SharedFiles.readJson(_cacheName(path));
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(Uri.parse('$_base$path'));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close();
      final body = await utf8.decoder.bind(response).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('Ganjoor returned HTTP ${response.statusCode}',
            uri: Uri.parse('$_base$path'));
      }
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      try { await SharedFiles.writeJson(_cacheName(path), decoded); } catch (_) {}
      return decoded;
    } catch (_) {
      if (cached != null) return cached;
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  static List<Map<String, dynamic>> rows(dynamic value) {
    dynamic list = value;
    if (value is Map) {
      for (final key in ['Poems', 'poems', 'Books', 'books', 'Items',
        'items', 'Results', 'results', 'Data', 'data']) {
        if (value[key] is List) { list = value[key]; break; }
      }
    }
    if (list is! List) return const [];
    return list.whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e)).toList(growable: false);
  }

  static Future<dynamic> _apiJson(String path) async {
    final cacheKey = _cacheName('api_$path');
    final cached = await SharedFiles.readJson(cacheKey);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.getUrl(Uri.parse('$_apiBase/$path'));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
          const Duration(seconds: 18));
      final body = await utf8.decoder.bind(response).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('Ganjoor API HTTP ${response.statusCode}');
      }
      final decoded = jsonDecode(body);
      try { await SharedFiles.writeJson(cacheKey, {'payload': decoded}); }
      catch (_) {}
      return decoded;
    } catch (_) {
      if (cached != null && cached['payload'] != null) return cached['payload'];
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  static Future<List<Map<String, dynamic>>> bookCatalog() async {
    try {
      final packed = await GanjoorPack.readJson('catalog/books.json');
      if (packed != null) return rows(packed);
    } catch (_) {}
    final data = await _apiJson('api/ganjoor/book-catalog');
    return rows(data);
  }

  static Future<List<Map<String, dynamic>>> searchPoems(String term) {
    final q = term.trim();
    if (q.isEmpty) return Future.value(const []);
    return _poemSearchCache.putIfAbsent(q, () async {
      final uri = Uri(
        path: '/api/ganjoor/poems/search',
        queryParameters: {'term': q, 'page': '1', 'pageSize': '40'},
      );
      final data = await _apiJson(uri.toString().replaceFirst('/', ''));
      return rows(data);
    });
  }

  static Future<List<Map<String, dynamic>>> searchPoemsForTerms(
    List<String> terms,
  ) async {
    final uniqueTerms = terms.map((e) => e.trim())
        .where((e) => e.isNotEmpty).toSet().take(3).toList();
    if (uniqueTerms.isEmpty) return const [];
    final groups = await Future.wait(uniqueTerms.map(searchPoems));
    final merged = <String, Map<String, dynamic>>{};
    for (final group in groups) {
      for (final poem in group) {
        final key = (poem['FullUrl'] ?? poem['fullUrl'] ??
            poem['Title'] ?? poem['title'] ?? '').toString();
        if (key.isNotEmpty) merged.putIfAbsent(key, () => poem);
      }
    }
    return merged.values.take(5).toList(growable: false);
  }

  static Future<Map<String, int>> stats() =>
      _statsFuture ??= _loadStats();

  static int _manifestCount(
    Map<String, dynamic> manifest,
    List<String> keys, {
    required int fallback,
  }) {
    for (final key in keys) {
      final raw = manifest[key];
      final value = raw is num
          ? raw.toInt()
          : int.tryParse(raw?.toString().replaceAll(',', '').trim() ?? '');
      if (value != null && value > 0) return value;
    }
    return fallback;
  }

  static Future<Map<String, int>> _loadStats() async {
    var poets = fallbackStats['poets']!;
    var books = fallbackStats['books']!;
    var poems = fallbackPoemCount;
    var people = 0;
    var locations = 0;
    var literaryDevices = 0;
    var literaryConcepts = 0;
    var literaryTags = 0;
    try {
      final manifest = await json('manifest.json');
      poets = _manifestCount(
        manifest,
        const ['PoetsCount', 'poetsCount'],
        fallback: rows(manifest['Poets'] ?? manifest['poets']).length,
      );
      poems = _manifestCount(
        manifest,
        const [
          'PoemsCount',
          'poemsCount',
          'PoemCount',
          'poemCount',
          'TotalPoems',
          'totalPoems',
        ],
        fallback: fallbackPoemCount,
      );
      people = _manifestCount(manifest, const ['PeopleCount'], fallback: 0);
      locations = _manifestCount(manifest, const ['LocationsCount'], fallback: 0);
      literaryDevices = _manifestCount(manifest, const ['LiteraryDevicesCount'], fallback: 0);
      literaryConcepts = _manifestCount(manifest, const ['LiteraryConceptsCount'], fallback: 0);
      literaryTags = _manifestCount(manifest, const ['LiteraryTagsCount'], fallback: 0);
    } catch (_) {
      // Keep the last published corpus count instead of replacing it with 0.
    }
    try {
      books = (await bookCatalog()).length;
    } catch (_) {}
    return {
      'poets': poets,
      'books': books,
      'poems': poems,
      'people': people,
      'locations': locations,
      'literaryDevices': literaryDevices,
      'literaryConcepts': literaryConcepts,
      'literaryTags': literaryTags,
    };
  }
}

class _PoemUsageCard extends StatelessWidget {
  final List<String> words;
  final String title;
  const _PoemUsageCard({
    required this.words,
    this.title = 'شعرهایی که این واژه در آن‌ها آمده',
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: GanjoorData.searchPoemsForTerms(words),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done ||
            !snapshot.hasData || snapshot.data!.isEmpty) {
          return const SizedBox.shrink();
        }
        final poems = snapshot.data!.take(3).toList();
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: pal.pillC,
            borderRadius: BorderRadius.circular(capR(54)),
            border: Border.all(color: pal.div),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(title,
                  textAlign: TextAlign.right,
                  style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700,
                      fontSize: 13.5)),
              const SizedBox(height: 6),
              for (final poem in poems)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    poem['Title']?.toString() ?? poem['title']?.toString() ?? 'شعر',
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: pal.ink, fontSize: 12.5),
                  ),
                  subtitle: Text(
                    poem['PoetName']?.toString() ??
                        poem['PoetNickname']?.toString() ??
                        poem['poetName']?.toString() ?? '',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: pal.muted, fontSize: 11),
                  ),
                  trailing: Icon(LucideIcons.chevronLeft,
                      size: 16, color: pal.muted),
                  onTap: () {
                    final full = (poem['FullUrl'] ?? poem['fullUrl'] ?? '')
                        .toString().replaceFirst(RegExp(r'^/'), '');
                    if (full.isEmpty) return;
                    Navigator.of(context).push(_softRoute(GanjoorPoemPage(
                      title: poem['Title']?.toString() ?? 'شعر',
                      path: 'poets/$full.json',
                    )));
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class GanjoorPage extends StatefulWidget {
  final Dictionary? dictionary;
  final Set<String>? liked;
  final Set<String>? favorites;
  final Future<void> Function(String)? onToggleLike;
  final Future<void> Function(String)? onToggleBookmark;
  final void Function(Entry)? onOpenEntry;

  const GanjoorPage({
    super.key,
    this.dictionary,
    this.liked,
    this.favorites,
    this.onToggleLike,
    this.onToggleBookmark,
    this.onOpenEntry,
  });
  @override
  State<GanjoorPage> createState() => _GanjoorPageState();
}

class _GanjoorPageState extends State<GanjoorPage> {
  late Future<Map<String, dynamic>> _manifest = GanjoorData.json('manifest.json');
  late final Future<List<Map<String, dynamic>>> _books = GanjoorData.bookCatalog();
  String _query = '';
  int _filter = 0; // poets, books
  int _view = 0; // list, two columns, cards
  late final PageController _collectionPager = PageController(initialPage: _filter);

  @override
  void dispose() {
    _collectionPager.dispose();
    super.dispose();
  }

  String _value(Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      final value = row[key];
      if (value != null && value.toString().trim().isNotEmpty) return value.toString();
    }
    return '';
  }

  bool _matches(Map<String, dynamic> row, String query) {
    if (query.isEmpty) return true;
    return row.values.any((v) => v != null &&
        v.toString().toLowerCase().contains(query.toLowerCase()));
  }

  void _queryChanged(String value) {
    setState(() => _query = value.trim());
  }

  Future<void> _manageOfflinePack() async {
    var installed = await GanjoorPack.isInstalled();
    if (!mounted) return;
    var downloading = false;
    var received = 0;
    var total = 0;
    String? error;
    await showSpringBottomSheet<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          title: Text('محتوای بدون کلید ورودنت گنجور',
              textAlign: TextAlign.right,
              style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                installed
                    ? 'بستهٔ شعر روی دستگاه نصب است. فایل فشرده باقی می‌ماند و فقط قطعهٔ لازم هنگام خواندن باز می‌شود.'
                    : 'با دانلود این بسته، متن شعرها و فهرست کتاب‌ها از حافظهٔ دستگاه خوانده می‌شوند؛ کل دیتابیس استخراج نمی‌شود.',
                textAlign: TextAlign.right,
                style: TextStyle(color: pal.muted, height: 1.8),
              ),
              if (downloading) ...[
                const SizedBox(height: 16),
                LinearProgressIndicator(
                  value: total > 0 ? received / total : null,
                  color: pal.sel,
                  backgroundColor: pal.div,
                ),
                const SizedBox(height: 8),
                Text(
                  total > 0
                      ? '${(received / (1024 * 1024)).toStringAsFixed(1)} از ${(total / (1024 * 1024)).toStringAsFixed(1)} مگابایت'
                      : 'در حال دریافت…',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: pal.muted, fontSize: 11),
                ),
              ],
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, textAlign: TextAlign.right,
                    style: const TextStyle(color: Colors.redAccent)),
              ],
            ],
          ),
          actions: [
            if (installed && !downloading)
              TextButton(
                onPressed: () async {
                  await GanjoorPack.remove();
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  if (mounted) setState(() {});
                },
                child: const Text('حذف بسته'),
              ),
            TextButton(
              onPressed: downloading ? null : () => Navigator.pop(dialogContext),
              child: const Text('بستن'),
            ),
            FilledButton(
              onPressed: downloading
                  ? null
                  : () async {
                      setDialogState(() {
                        downloading = true;
                        received = 0;
                        total = 0;
                        error = null;
                      });
                      try {
                        await GanjoorPack.download(
                          onProgress: (value, length) {
                            if (!dialogContext.mounted) return;
                            setDialogState(() {
                              received = value;
                              total = length;
                            });
                          },
                        );
                        installed = true;
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                        if (mounted) setState(() {});
                      } catch (e) {
                        if (dialogContext.mounted) {
                          setDialogState(() {
                            error = 'دانلود بسته انجام نشد: $e';
                          });
                        }
                      } finally {
                        if (dialogContext.mounted) {
                          setDialogState(() => downloading = false);
                        }
                      }
                    },
              child: Text(installed ? 'به‌روزرسانی' : 'دانلود بسته'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSourceInfo() {
    showTopBanner(
      context,
      title: 'داده‌های کتابخانهٔ شعر',
      message: 'با نصب بسته، متن‌ها و فهرست کتاب‌ها از فایل فشردهٔ محلی خوانده می‌شوند. در نبود بسته، مسیر برخط فعلی حفظ می‌شود؛ جست‌وجوی متن شعر همچنان از API گنجور است.',
    );
  }

  void _openPoet(Map<String, dynamic> poet) {
    final full = _value(poet, ['FullUrl', 'fullUrl', 'Url', 'url']);
    if (full.isEmpty) return;
    Navigator.of(context).push(_softRoute(GanjoorNodePage(
      title: _value(poet, ['Nickname', 'nickname', 'Name', 'name']).isEmpty
          ? 'شاعر' : _value(poet, ['Nickname', 'nickname', 'Name', 'name']),
      path: full.replaceFirst(RegExp(r'^/'), ''),
      dictionary: widget.dictionary,
      liked: widget.liked,
      favorites: widget.favorites,
      onToggleLike: widget.onToggleLike,
      onToggleBookmark: widget.onToggleBookmark,
      onOpenEntry: widget.onOpenEntry,
    )));
  }

  void _openBook(Map<String, dynamic> book) {
    final full = _value(book, ['FullUrl', 'fullUrl', 'Url', 'url']);
    if (full.isEmpty) return;
    Navigator.of(context).push(_softRoute(GanjoorNodePage(
      title: _value(book, ['Title', 'title', 'Name', 'name']).isEmpty
          ? 'کتاب' : _value(book, ['Title', 'title', 'Name', 'name']),
      path: full.replaceFirst(RegExp(r'^/'), ''),
      dictionary: widget.dictionary,
      liked: widget.liked,
      favorites: widget.favorites,
      onToggleLike: widget.onToggleLike,
      onToggleBookmark: widget.onToggleBookmark,
      onOpenEntry: widget.onOpenEntry,
    )));
  }

  Widget _resultTile({
    required Map<String, dynamic> item,
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    if (_view == 2) {
      return Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: pal.cardC,
            borderRadius: BorderRadius.circular(capR(96)),
            border: Border.all(color: pal.div.withValues(alpha: .7)),
          ),
          child: Row(
            textDirection: TextDirection.rtl,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, color: pal.sel, size: 16),
              const SizedBox(width: 5),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(title, textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl, maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: pal.ink, fontSize: 10.5,
                            fontWeight: FontWeight.w700)),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subtitle, textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl, maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: pal.muted, fontSize: 9)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Pressable(
      onTap: onTap,
      child: Container(
        height: _view == 1 ? 68 : 64,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: _view == 1 ? pal.cardC : Colors.transparent,
          borderRadius: BorderRadius.circular(capR(_view == 1 ? 68 : 64)),
          border: _view == 1 ? Border.all(color: pal.div) : null,
        ),
        child: Row(
          children: [
            Icon(icon, color: pal.sel, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(title, textAlign: TextAlign.right,
                      textDirection: TextDirection.rtl, maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: pal.ink, fontWeight: FontWeight.w600)),
                  if (subtitle.isNotEmpty)
                    Text(subtitle, textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl, maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: pal.muted, fontSize: 11.5)),
                ],
              ),
            ),
            Icon(LucideIcons.chevronLeft, color: pal.muted, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _section(
    String title,
    List<Map<String, dynamic>> items,
    IconData icon,
    String Function(Map<String, dynamic>) titleOf,
    String Function(Map<String, dynamic>) subtitleOf,
    void Function(Map<String, dynamic>) onTap,
  ) {
    if (items.isEmpty) return const SizedBox.shrink();
    final grid = _view != 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
          child: Row(
            children: [
              Text(title, textAlign: TextAlign.right,
                  style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700,
                      fontSize: 14)),
              const Spacer(),
              Text(faNum(items.length),
                  style: TextStyle(color: pal.faint, fontSize: 11)),
            ],
          ),
        ),
        AnimatedSize(
          duration: Motion.slow,
          curve: Motion.spring,
          alignment: Alignment.topCenter,
          child: KeyedSubtree(
            key: ValueKey(_view),
            child: grid
                ? GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _view == 1 ? 2 : 4,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: _view == 1 ? 68 : null,
                      childAspectRatio: 1,
                    ),
                    itemBuilder: (_, i) => _resultTile(
                      item: items[i],
                      title: titleOf(items[i]),
                      subtitle: subtitleOf(items[i]),
                      icon: icon,
                      onTap: () => onTap(items[i]),
                    ),
                  )
                : Column(
                    children: items
                        .map((item) => _resultTile(
                              item: item,
                              title: titleOf(item),
                              subtitle: subtitleOf(item),
                              icon: icon,
                              onTap: () => onTap(item),
                            ))
                        .toList(growable: false),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _collectionPage({
    required String title,
    required List<Map<String, dynamic>> rows,
    required String emptyLabel,
    required IconData icon,
    required String Function(Map<String, dynamic>) titleOf,
    required String Function(Map<String, dynamic>) subtitleOf,
    required void Function(Map<String, dynamic>) onOpen,
  }) {
    if (rows.isEmpty) {
      return Center(
        child: Text(
          emptyLabel,
          textAlign: TextAlign.center,
          style: TextStyle(color: pal.muted),
        ),
      );
    }
    return edgeFade(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 30),
        children: [
          _section(
            title,
            rows,
            icon,
            titleOf,
            subtitleOf,
            onOpen,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pal.bg,
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
                child: Row(
                  children: [
                    const BackIconButton(),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'کتابخانهٔ شعر',
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          color: pal.ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'محتوای بدون کلید ورودنت',
                      onPressed: _manageOfflinePack,
                      icon: Icon(LucideIcons.download, color: pal.muted, size: 20),
                    ),
                    IconButton(
                      tooltip: 'دربارهٔ منبع',
                      onPressed: _showSourceInfo,
                      icon: Icon(LucideIcons.info, color: pal.muted, size: 20),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: LiquidGlass(
                  radius: capR(54),
                  refraction: 2.2,
                  tint: pal.cardC.withValues(alpha: 0.12),
                  child: TextField(
                    onChanged: _queryChanged,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  decoration: InputDecoration(
                    hintText: 'جست‌وجو در شاعر و کتاب',
                    prefixIcon: Icon(LucideIcons.search, color: pal.muted),
                    filled: false,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(capR(54)),
                      borderSide: BorderSide.none,
                    ),
                  ),
                    ),
                  ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: Row(
                  children: [
                    for (var i = 0; i < 2; i++)
                      Expanded(
                        child: Pressable(
                          onTap: () {
                            if (_filter == i) return;
                            _collectionPager.animateToPage(
                              i,
                              duration: Motion.base,
                              curve: Motion.spring,
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Text(
                              ['شاعران', 'کتاب‌ها'][i],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _filter == i
                                    ? pal.ink
                                    : pal.muted.withValues(alpha: 0.62),
                                fontSize: 12,
                                fontWeight: _filter == i
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: Row(
                  children: [
                    Text(
                      ['فهرست', 'دوستونه', 'کاشی‌ای'][_view],
                      style: TextStyle(color: pal.muted, fontSize: 11),
                    ),
                    const Spacer(),
                    for (var i = 0; i < 3; i++)
                      Pressable(
                        onTap: () => setState(() => _view = i),
                        child: AnimatedContainer(
                          duration: Motion.base,
                          curve: Motion.spring,
                          margin: const EdgeInsets.only(left: 7),
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: _view == i ? pal.pillC : Colors.transparent,
                            borderRadius: BorderRadius.circular(capR(54)),
                          ),
                          child: Icon(
                            [LucideIcons.list, LucideIcons.grid3x3,
                              LucideIcons.panelLeft][i],
                            size: 18,
                            color: _view == i ? pal.sel : pal.muted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<Map<String, dynamic>>(
                  future: _manifest,
                  builder: (context, manifestSnapshot) {
                    if (manifestSnapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (!manifestSnapshot.hasData || manifestSnapshot.hasError) {
                      return _ganjoorError(
                        'دریافت فهرست شاعران انجام نشد.',
                        () => setState(() => _manifest = GanjoorData.json('manifest.json')),
                      );
                    }
                    final poets = GanjoorData.rows(
                      manifestSnapshot.data!['Poets'],
                    ).where((p) => _matches(p, _query)).toList();
                    return FutureBuilder<List<Map<String, dynamic>>>(
                      future: _books,
                      builder: (context, bookSnapshot) {
                        if (_filter == 1 &&
                            bookSnapshot.connectionState != ConnectionState.done) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        final books = (bookSnapshot.data ??
                                const <Map<String, dynamic>>[])
                            .where((b) => _matches(b, _query))
                            .toList();
                        return PageView(
                          controller: _collectionPager,
                          onPageChanged: (page) {
                            if (_filter != page) setState(() => _filter = page);
                          },
                          children: [
                            _collectionPage(
                              title: 'شاعران',
                              rows: poets,
                              emptyLabel: 'شاعری پیدا نشد',
                              icon: LucideIcons.user,
                              titleOf: (row) => _value(row, [
                                'Nickname', 'nickname', 'Name', 'name',
                              ]),
                              subtitleOf: (row) => _value(row, [
                                'Bio', 'bio', 'Period', 'period',
                              ]),
                              onOpen: _openPoet,
                            ),
                            _collectionPage(
                              title: 'کتاب‌ها و مجموعه‌ها',
                              rows: books,
                              emptyLabel: 'کتابی پیدا نشد',
                              icon: LucideIcons.notebookPen,
                              titleOf: (row) => _value(row, [
                                'Title', 'title', 'Name', 'name',
                              ]),
                              subtitleOf: (row) => _value(row, [
                                'PoetName', 'PoetNickname', 'poetName',
                              ]),
                              onOpen: _openBook,
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _ganjoorBreadcrumb(
  BuildContext context, {
  required String fullTitle,
  required String path,
  Dictionary? dictionary,
  Set<String>? liked,
  Set<String>? favorites,
  Future<void> Function(String)? onToggleLike,
  Future<void> Function(String)? onToggleBookmark,
  void Function(Entry)? onOpenEntry,
}) {
  final titles = fullTitle
      .split(RegExp(r'\s*[»›>]+\s*'))
      .where((part) => part.trim().isNotEmpty)
      .toList();
  var cleanPath = path.replaceFirst(RegExp(r'^/'), '');
  if (cleanPath.startsWith('poets/')) {
    cleanPath = cleanPath.substring('poets/'.length);
  }
  cleanPath = cleanPath.replaceFirst(RegExp(r'\.json$'), '');
  final segments = cleanPath
      .split('/')
      .where((part) => part.trim().isNotEmpty)
      .toList();

  return SizedBox(
    height: 24,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < titles.length; i++) ...[
            if (i < titles.length - 1 && i < segments.length - 1)
              Pressable(
                onTap: () {
                  final target = segments.take(i + 1).join('/');
                  Navigator.of(context).pushAndRemoveUntil(
                    _softRoute(
                      GanjoorNodePage(
                        title: titles[i],
                        path: target,
                        dictionary: dictionary,
                        liked: liked,
                        favorites: favorites,
                        onToggleLike: onToggleLike,
                        onToggleBookmark: onToggleBookmark,
                        onOpenEntry: onOpenEntry,
                      ),
                    ),
                    (route) => route.isFirst,
                  );
                },
                child: Text(
                  titles[i],
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    color: pal.sel,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else
              Text(
                titles[i],
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  color: pal.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (i < titles.length - 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Icon(
                  LucideIcons.chevronLeft,
                  color: pal.faint,
                  size: 12,
                ),
              ),
          ],
        ],
      ),
    ),
  );
}

class GanjoorNodePage extends StatefulWidget {
  final String title;
  final String path;
  final int depth;
  final Dictionary? dictionary;
  final Set<String>? liked;
  final Set<String>? favorites;
  final Future<void> Function(String)? onToggleLike;
  final Future<void> Function(String)? onToggleBookmark;
  final void Function(Entry)? onOpenEntry;

  const GanjoorNodePage({
    super.key,
    required this.title,
    required this.path,
    this.depth = 0,
    this.dictionary,
    this.liked,
    this.favorites,
    this.onToggleLike,
    this.onToggleBookmark,
    this.onOpenEntry,
  });
  @override
  State<GanjoorNodePage> createState() => _GanjoorNodePageState();
}

class _GanjoorNodePageState extends State<GanjoorNodePage> {
  late Future<Map<String, dynamic>> _future = _load();
  bool _bookLiked = false;
  bool _bookmarked = false;

  @override
  void initState() {
    super.initState();
    final key = 'book:${widget.path}';
    _bookLiked = widget.liked?.contains(key) ?? false;
    _bookmarked = widget.favorites?.contains(key) ?? false;
  }

  Future<Map<String, dynamic>> _load() =>
      GanjoorData.json('poets/${widget.path}/_cat.json');

  void _openCategory(Map<String, dynamic> category) {
    final path = category['FullUrl']?.toString() ?? '';
    if (path.isEmpty) return;
    Navigator.of(context).push(
      _softRoute(
        GanjoorNodePage(
          title: category['Title']?.toString() ?? 'مجموعه',
          path: path.replaceFirst(RegExp(r'^/'), ''),
          depth: widget.depth + 1,
          dictionary: widget.dictionary,
          liked: widget.liked,
          favorites: widget.favorites,
          onToggleLike: widget.onToggleLike,
          onToggleBookmark: widget.onToggleBookmark,
          onOpenEntry: widget.onOpenEntry,
        ),
      ),
    );
  }

  void _openPoem(Map<String, dynamic> poem) {
    final path = poem['FullUrl']?.toString() ?? '';
    if (path.isEmpty) return;
    Navigator.of(context).push(
      _softRoute(
        GanjoorPoemPage(
          title: poem['Title']?.toString() ?? 'شعر',
          path: 'poets/${path.replaceFirst(RegExp(r'^/'), '')}.json',
          dictionary: widget.dictionary,
          liked: widget.liked,
          favorites: widget.favorites,
          onToggleLike: widget.onToggleLike,
          onToggleBookmark: widget.onToggleBookmark,
          onOpenEntry: widget.onOpenEntry,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return subScaffold(
      widget.title,
      FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return _ganjoorError(
              'بارگذاری این بخش انجام نشد.',
              () => setState(() => _future = _load()),
            );
          }
          final data = snapshot.data!;
          final fullTitle = data['FullTitle']?.toString() ?? widget.title;
          final categories = (data['ChildCats'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          final poems = (data['Poems'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          return edgeFade(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _ganjoorBreadcrumb(
                              context,
                              fullTitle: fullTitle,
                              path: widget.path,
                              dictionary: widget.dictionary,
                              liked: widget.liked,
                              favorites: widget.favorites,
                              onToggleLike: widget.onToggleLike,
                              onToggleBookmark: widget.onToggleBookmark,
                              onOpenEntry: widget.onOpenEntry,
                            ),
                          ),
                        ),
                        if (widget.depth == 1) ...[
                          const SizedBox(width: 8),
                          LikeBookmarkButtons(
                            liked: _bookLiked,
                            bookmarked: _bookmarked,
                            onToggleLike: () async {
                              setState(() => _bookLiked = !_bookLiked);
                              await widget.onToggleLike
                                  ?.call('book:${widget.path}');
                            },
                            onToggleBookmark: () async {
                              setState(() => _bookmarked = !_bookmarked);
                              await widget.onToggleBookmark
                                  ?.call('book:${widget.path}');
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    kNavClearance,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      if ((data['Description']?.toString() ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(
                            data['Description'].toString(),
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              color: pal.muted,
                              height: 1.9,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      for (var i = 0; i < categories.length; i++)
                        Enter(
                          index: i,
                          child: ListTile(
                            leading: Icon(LucideIcons.folder, color: pal.sel),
                            title: Text(
                              categories[i]['Title']?.toString() ?? '',
                              textAlign: TextAlign.right,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(color: pal.ink),
                            ),
                            trailing: Icon(
                              LucideIcons.chevronLeft,
                              color: pal.muted,
                              size: 18,
                            ),
                            onTap: () => _openCategory(categories[i]),
                          ),
                        ),
                      if (categories.isNotEmpty && poems.isNotEmpty)
                        Divider(height: 18, color: pal.div),
                      for (var i = 0; i < poems.length; i++)
                        Enter(
                          index: categories.length + i,
                          child: ListTile(
                            leading: Icon(LucideIcons.fileText, color: pal.muted),
                            title: Text(
                              poems[i]['Title']?.toString() ?? '',
                              textAlign: TextAlign.right,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(color: pal.ink),
                            ),
                            trailing: Icon(
                              LucideIcons.chevronLeft,
                              color: pal.muted,
                              size: 18,
                            ),
                            onTap: () => _openPoem(poems[i]),
                          ),
                        ),
                    ]),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class GanjoorPoemPage extends StatefulWidget {
  final String title;
  final String path;
  final Dictionary? dictionary;
  final Set<String>? liked;
  final Set<String>? favorites;
  final Future<void> Function(String)? onToggleLike;
  final Future<void> Function(String)? onToggleBookmark;
  final void Function(Entry)? onOpenEntry;
  final bool backOnLeft;

  const GanjoorPoemPage({
    super.key,
    required this.title,
    required this.path,
    this.dictionary,
    this.liked,
    this.favorites,
    this.onToggleLike,
    this.onToggleBookmark,
    this.onOpenEntry,
    this.backOnLeft = false,
  });
  @override
  State<GanjoorPoemPage> createState() => _GanjoorPoemPageState();
}

class _GanjoorPoemPageState extends State<GanjoorPoemPage> {
  late Future<Map<String, dynamic>> _future =
      GanjoorData.json(widget.path);

  String _normalizeVerseToken(String value) => value
      .replaceAll('\u064a', '\u06cc')
      .replaceAll('\u0643', '\u06a9')
      .replaceAll(String.fromCharCode(0x200c), '')
      .trim();

  List<Entry> _relatedEntries(String text) {
    final dictionary = widget.dictionary;
    if (dictionary == null) return const [];
    final tokens = text
        .split(RegExp('[\\s\u060c\u061b,.!?\u061f:()\u00ab\u00bb\\[\\]{}\u2026]+'))
        .map(_normalizeVerseToken)
        .where((word) => word.length >= 3)
        .toSet();
    if (tokens.isEmpty) return const [];
    return dictionary.entries.where((entry) {
      if (tokens.contains(_normalizeVerseToken(entry.ar))) return true;
      return entry.fa.any((meaning) {
        final normalized = _normalizeVerseToken(meaning);
        if (tokens.contains(normalized)) return true;
        return normalized
            .split(RegExp('[\\s\u060c\u061b,.!?\u061f:()\u00ab\u00bb]+'))
            .any(tokens.contains);
      });
    }).take(8).toList(growable: false);
  }

  Future<void> _toggleLocalContent(String file, String key) async {
    final current = await SharedFiles.readJson(file);
    final values = ((current?['words'] as List?) ?? const [])
        .map((value) => value.toString())
        .toSet();
    values.contains(key) ? values.remove(key) : values.add(key);
    await SharedFiles.writeJson(file, {'words': values.toList()});
  }

  void _showCouplet(
    int index,
    List<String> lines, {
    String? meaning,
    String? breadcrumb,
  }) {
    final key = 'poem:${widget.path}#$index';
    final related = _relatedEntries(lines.join(' '));
    final path = (breadcrumb ?? widget.title).replaceAll(' » ', ' > ');
    final summary = meaning?.trim();
    final card = ShareCardData(
      title: lines.join('\n'),
      lines: const [],
      breadcrumb: path,
      meaning: summary == null || summary.isEmpty ? null : summary,
      caption: 'بیت ${faNum(index + 1)} · گنجور',
    );
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: const AnimationStyle(
        curve: Motion.bouncy,
        reverseCurve: Motion.snappy,
        duration: Motion.slow,
        reverseDuration: Motion.base,
      ),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(capR(58))),
      ),
      builder: (sheetContext) => PopupSheetFrame(child: (LiquidGlass(
        radius: capR(56),
        tint: pal.cardC.withValues(alpha: 0.12),
        child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * .92,
        ),
        child: SingleChildScrollView(
          child: DetailSheet(
            card: card,
            initialLiked: widget.liked?.contains(key) ?? false,
            initialBookmarked: widget.favorites?.contains(key) ?? false,
            onToggleLike: () async {
              final callback = widget.onToggleLike;
              if (callback != null) {
                await callback(key);
              } else {
                await _toggleLocalContent('liked.json', key);
              }
            },
            onToggleBookmark: () async {
              final callback = widget.onToggleBookmark;
              if (callback != null) {
                await callback(key);
              } else {
                await _toggleLocalContent('favorites.json', key);
              }
            },
            relatedEntries: related,
            copyableLines: lines,
            onOpenRelatedEntry: widget.onOpenEntry == null
                ? null
                : (entry) {
                    Navigator.of(sheetContext).pop();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      widget.onOpenEntry?.call(entry);
                    });
                  },
          ),
        ),
      )
      ))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return subScaffold(
      widget.title,
      FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return _ganjoorError(
              'دریافت شعر انجام نشد.',
              () => setState(() => _future = GanjoorData.json(widget.path)),
            );
          }
          final data = snapshot.data!;
          final fullTitle = data['FullTitle']?.toString() ?? widget.title;
          final verses = (data['Verses'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          final couplets = <int, List<String>>{};
          final coupletMeanings = <int, String>{};
          for (final verse in verses) {
            final index = (verse['CoupletIndex'] as num?)?.toInt() ?? -1;
            if (index < 0) continue;
            couplets.putIfAbsent(index, () => <String>[]);
            couplets[index]!.add(verse['Text']?.toString() ?? '');
            final summary = verse['CoupletSummary']?.toString().trim();
            if (summary != null && summary.isNotEmpty) {
              coupletMeanings.putIfAbsent(index, () => summary);
            }
          }
          final ordered = couplets.keys.toList()..sort();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _ganjoorBreadcrumb(
                    context,
                    fullTitle: fullTitle,
                    path: widget.path,
                    dictionary: widget.dictionary,
                    liked: widget.liked,
                    favorites: widget.favorites,
                    onToggleLike: widget.onToggleLike,
                    onToggleBookmark: widget.onToggleBookmark,
                    onOpenEntry: widget.onOpenEntry,
                  ),
                ),
              ),
              Expanded(
                child: edgeFade(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 10, 22, kNavClearance),
                    children: [
                      if ((data['PoemSummary']?.toString() ?? '').isNotEmpty)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 18),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: pal.cardC,
                            borderRadius: BorderRadius.circular(capR(54)),
                          ),
                          child: Text(
                            data['PoemSummary'].toString(),
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              color: pal.muted,
                              height: 1.9,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      if (data['Metre'] is Map &&
                          (data['Metre']['Rhythm']?.toString() ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Text(
                            'وزن: ${data['Metre']['Rhythm']}',
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(color: pal.faint, fontSize: 12),
                          ),
                        ),
                      for (var i = 0; i < ordered.length; i++)
                        Enter(
                          index: i,
                          child: Hero(
                            tag: 'poem:${widget.path}#${ordered[i]}',
                            child: Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                onTap: () => _showCouplet(
                                  ordered[i],
                                  couplets[ordered[i]]!,
                                  meaning: coupletMeanings[ordered[i]],
                                  breadcrumb: fullTitle,
                                ),
                                borderRadius: BorderRadius.circular(capR(52)),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: pal.pillC,
                                    borderRadius: BorderRadius.circular(capR(52)),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        couplets[ordered[i]]!.first,
                                        textAlign: TextAlign.center,
                                        textDirection: TextDirection.rtl,
                                        style: TextStyle(
                                          color: pal.ink,
                                          fontSize: 16,
                                          height: 1.9,
                                        ),
                                      ),
                                      if (couplets[ordered[i]]!.length > 1) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          couplets[ordered[i]]![1],
                                          textAlign: TextAlign.center,
                                          textDirection: TextDirection.rtl,
                                          style: TextStyle(
                                            color: pal.ink,
                                            fontSize: 16,
                                            height: 1.9,
                                          ),
                                        ),
                                      ],
                                      if ((coupletMeanings[ordered[i]] ?? '').isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          coupletMeanings[ordered[i]]!,
                                          textAlign: TextAlign.right,
                                          textDirection: TextDirection.rtl,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: pal.muted,
                                            fontSize: 12,
                                            height: 1.65,
                                          ),
                                        ),
                                      ],
                                      Builder(
                                        builder: (context) {
                                          final coupletIndex = ordered[i];
                                          final literaryTags = (data['LiteraryTags'] as List? ?? const [])
                                              .whereType<Map>()
                                              .map((row) => Map<String, dynamic>.from(row))
                                              .where((tag) =>
                                                  ((tag['CoupletIndex'] as num?)?.toInt() ?? -2) == coupletIndex ||
                                                  ((tag['CoupletIndex'] as num?)?.toInt() ?? -2) == -1)
                                              .toList(growable: false);
                                          final contextTags = (data['Tags'] as List? ?? const [])
                                              .whereType<Map>()
                                              .map((row) => Map<String, dynamic>.from(row))
                                              .where((tag) =>
                                                  ((tag['CoupletIndex'] as num?)?.toInt() ?? -2) == coupletIndex ||
                                                  ((tag['CoupletIndex'] as num?)?.toInt() ?? -2) == -1)
                                              .toList(growable: false);
                                          return GanjoorCoupletAnnotations(
                                            literaryTags: literaryTags,
                                            contextTags: contextTags,
                                            lines: couplets[coupletIndex]!,
                                            poemId: (data['Id'] as num?)?.toInt() ?? -1,
                                            coupletIndex: coupletIndex,
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Text(
                        'متن شعر از گنجور — github.com/hrmoh',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: pal.faint, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
      backOnLeft: widget.backOnLeft,
    );
  }
}

Widget _ganjoorError(String message, VoidCallback retry) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.cloud, size: 30, color: pal.muted),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: pal.muted, height: 1.8),
          ),
          const SizedBox(height: 14),
          TextButton.icon(
            onPressed: retry,
            icon: Icon(LucideIcons.refreshCw, color: pal.sel),
            label: const Text('تلاش دوباره'),
          ),
        ],
      ),
    ),
  );
}

// ================= Keyboard guide =================
class _ArioLearningPathPainter extends CustomPainter {
  final List<Offset> points;
  final Color color;
  const _ArioLearningPathPainter({required this.points, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final next = points[i];
      final middleY = (previous.dy + next.dy) / 2;
      // Alternate stable straight and curved links for a varied winding trail.
      final bendSeed = (i * 1664525 + 1013904223) & 0x7fffffff;
      if (bendSeed % 3 == 0) {
        path.lineTo(next.dx, next.dy);
      } else {
        final bend = (bendSeed % 2 == 0 ? 1.0 : -1.0) *
            (size.width * (.08 + (bendSeed % 13) / 100));
        path.cubicTo(
          previous.dx + bend,
          middleY - 18,
          next.dx - bend,
          middleY + 18,
          next.dx,
          next.dy,
        );
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ArioLearningPathPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.color != color;
}

class KeyboardGuidePage extends StatelessWidget {
  const KeyboardGuidePage({super.key});
  @override
  Widget build(BuildContext context) {
    return subScaffold(
      'صفحه‌کلید سورن',
      edgeFade(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: const [
            Text(
              'چیدمان و بازخورد لمسی صفحه‌کلید سورن با الهام از Samsung Keyboard بازطراحی شده است:\n\n'
              '• نوار بالا هنگام نوشتن جای خود را به پیشنهادها می‌دهد و با پیکان برمی‌گردد.\n'
              '• هنگام زدن فاصله یا کلید ورود، اصلاح و جایگزینی خودکار انجام می‌شود: میخام ← می‌خوام، سوال ← پرسش.\n'
              '• روی هر کلید نگه دارید: پنجره‌ای بالای کلید باز می‌شود با همهٔ نویسه‌های لایهٔ لایهٔ جایگزین و خویشاوندهای آن کلید؛ انگشت را بکشید و رها کنید تا همان نویسه بنشیند.\n'
              '• کلید لایهٔ جایگزین لایهٔ اعراب و شکل‌های عربی/همزه‌دار را روی کلیدها نشان می‌دهد؛ نگه‌داشتنش لایه را قفل می‌کند.\n'
              '• برای انگلیسی، روی کلید فاصله به چپ یا راست بکشید؛ زبان عوض می‌شود. نگه‌داشتن فاصله آن را به صفحهٔ حرکتِ نشانگر تبدیل می‌کند.\n'
              '• کلید نیم‌فاصله در ردیف پایین است؛ نگه‌داشتنش «چسبان» (ZWJ) می‌دهد.\n• رقم‌های عربی‌هندی نیز در صورت روشن‌بودن جایگزینی، به رقم‌های فارسی تبدیل می‌شوند.\n'
              '• کلید کنار فاصله «سفارشی» است: نگهش دارید و نمادی برگزینید؛ همان نماد روی کلید می‌ماند.\n'
              '• نگه‌داشتن نقطه، ده نماد و نشانهٔ پرکاربرد (اعراب و ؟) را باز می‌کند.\n'
              '• بخش شکلک از نوار ابزار باز می‌شود: دسته‌بندی، جست‌وجو با واژه (مثل گربه یا خنده)، شکلک‌های اخیر، و با نگه‌داشتن روی شکلک‌های آدم، رنگ پوست.\n'
              '• صفحهٔ دوم نمادها (کلید =<) پیوندحرف‌ها و نویسه‌نگاره‌های عربی را دارد: ﷽ ﷲ ﷺ ﷻ ﷼ و اعراب کامل و کشیده.\n'
              '• بخش حافظهٔ موقت از نوار ابزار باز می‌شود و بریده‌هایتان را نگه می‌دارد.\n'
              '• ارتفاع صفحه‌کلید از تنظیمات برنامه کم‌وزیاد می‌شود.\n'
              '• صفحه‌کلید از انتخاب‌های شما روی همین دستگاه یاد می‌گیرد.\n\n'
              'برای فعال‌کردن: نخست از دکمهٔ زیر تنظیمات صفحه‌کلید را باز کنید و «صفحه‌کلید سورن» را روشن کنید، سپس آن را به‌عنوان صفحه‌کلید کنونی برگزینید.',
              style: TextStyle(height: 2, fontSize: 15),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < steps.length; i++)
              Enter(
                index: i,
                child: _sourenInfoCard(
                  LucideIcons.circleHelp,
                  steps[i].$1,
                  steps[i].$2,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _sourenInfoCard(IconData icon, String title, String description) {
  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: pal.pillC,
      borderRadius: BorderRadius.circular(capR(54)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 23, color: pal.ink),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: pal.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style: TextStyle(color: pal.muted, height: 1.8, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

