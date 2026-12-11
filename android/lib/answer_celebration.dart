import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Bounded correct-answer celebration; static when reduced motion is enabled.
class AnswerCelebration extends StatefulWidget {
  final Widget child;
  final int trigger, streak, points, coins;
  final Color accent, secondary, foreground, surface;

  const AnswerCelebration({
    super.key, required this.child, required this.trigger, required this.streak,
    this.points = 0, this.coins = 0, required this.accent,
    required this.secondary, required this.foreground, required this.surface,
  });

  @override
  State<AnswerCelebration> createState() => _AnswerCelebrationState();
}

class _AnswerCelebrationState extends State<AnswerCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 820),
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  }

  @override
  void didUpdateWidget(covariant AnswerCelebration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger) {
      if (widget.trigger <= 0 || _reduceMotion) {
        _controller.stop();
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = _reduceMotion ? 1.0 : _controller.value;
      final spring = _reduceMotion ? 1.0 : 1.0 + .14 * math.exp(-5 * t) * math.sin(2.5 * math.pi * t);
      return Transform.scale(
        scale: spring,
        child: Stack(clipBehavior: Clip.none, children: [
          child!,
          if (!_reduceMotion && t < 1)
            Positioned.fill(child: IgnorePointer(child: CustomPaint(
              painter: _AnswerBurstPainter(progress: t, colors: [
                widget.accent, widget.secondary,
                widget.foreground.withValues(alpha: .72), widget.surface,
              ]),
            ))),
          if (widget.streak >= 2 && widget.trigger > 0)
            PositionedDirectional(top: -10, end: 12, child: IgnorePointer(child:
              Transform.scale(
                scale: _reduceMotion ? 1 : 1.0 + .12 * math.sin(math.pi * t),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.accent,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [BoxShadow(color: widget.accent.withValues(alpha: .28), blurRadius: 14, spreadRadius: 1)],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.local_fire_department_rounded,
                        size: 17.0 + math.min(widget.streak, 8).toDouble(), color: widget.surface),
                      const SizedBox(width: 4),
                      Text('${widget.streak}×', style: TextStyle(
                        color: widget.surface, fontSize: 12, fontWeight: FontWeight.w900)),
                    ]),
                  ),
                ),
              ),
            )),
          if (!_reduceMotion && t < .92 && (widget.points > 0 || widget.coins > 0))
            PositionedDirectional(top: 0, start: 8, child: IgnorePointer(child:
              Opacity(
                opacity: (1 - t).clamp(0.0, 1.0).toDouble(),
                child: Transform.translate(
                  offset: Offset(0.0, -54.0 * t),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (widget.points > 0) AnswerRewardChip(
                      label: '+${widget.points}', icon: Icons.stars_rounded,
                      color: widget.secondary, foreground: widget.foreground),
                    if (widget.points > 0 && widget.coins > 0) const SizedBox(width: 6),
                    if (widget.coins > 0) AnswerRewardChip(
                      label: '+${widget.coins}', icon: Icons.monetization_on_rounded,
                      color: widget.accent, foreground: widget.surface),
                  ]),
                ),
              ),
            )),
        ]),
      );
    },
  );
}

class AnswerRewardChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color, foreground;
  const AnswerRewardChip({super.key, required this.label, required this.icon, required this.color, required this.foreground});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color, borderRadius: BorderRadius.circular(999),
      boxShadow: [BoxShadow(color: color.withValues(alpha: .25), blurRadius: 12)],
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: foreground), const SizedBox(width: 4),
        Text(label, style: TextStyle(color: foreground, fontSize: 11, fontWeight: FontWeight.w900)),
      ]),
    ),
  );
}

class _AnswerBurstPainter extends CustomPainter {
  final double progress;
  final List<Color> colors;
  const _AnswerBurstPainter({required this.progress, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = Offset(size.width / 2, size.height / 2);
    final fade = (1 - progress).clamp(0.0, 1.0).toDouble();
    for (var i = 0; i < 22; i++) {
      final angle = math.pi * 2 * i / 22 + (i.isEven ? .08 : -.08);
      final distance = 18.0 + (i % 5) * 7.0 + 92.0 * progress;
      final position = center + Offset(math.cos(angle) * distance, math.sin(angle) * distance);
      final paint = Paint()..color = colors[i % colors.length].withValues(alpha: fade);
      final radius = (i % 3 == 0 ? 3.4 : 2.2) * fade;
      if (i.isEven) {
        canvas.drawCircle(position, radius, paint);
      } else {
        canvas.save();
        canvas.translate(position.dx, position.dy);
        canvas.rotate(angle + progress * 5);
        canvas.drawRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: radius * 2.4, height: radius * 1.2),
          const Radius.circular(2)), paint);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnswerBurstPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.colors != colors;
}
