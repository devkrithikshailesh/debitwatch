import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'format.dart';

/// Shared timing, so the whole app moves the same way.
class Motion {
  static const quick = Duration(milliseconds: 180);
  static const normal = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 700);
  static const curve = Curves.easeOutCubic;

  /// True when the person has asked the phone to cut down on animation.
  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// A light tick for selections and a firmer one for completed actions.
  static void tick() => HapticFeedback.selectionClick();
  static void thump() => HapticFeedback.lightImpact();
}

/// Fades a widget in while it rises a little, once, the first time it is
/// built. [order] delays later items so a list arrives top to bottom.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.order = 0});
  final Widget child;
  final int order;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final _curve = CurvedAnimation(parent: _controller, curve: Motion.curve);

  @override
  void initState() {
    super.initState();
    final wait = Duration(milliseconds: 45 * widget.order.clamp(0, 8));
    Future.delayed(wait, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return widget.child;
    return FadeTransition(
      opacity: _curve,
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, 14 * (1 - _curve.value)), child: child),
        child: widget.child,
      ),
    );
  }
}

/// Wraps each item of a screen in a [Reveal], skipping plain gaps so the
/// delays follow what the eye actually sees.
List<Widget> staggered(List<Widget> children) {
  var order = 0;
  return [
    for (final c in children)
      if (c is SizedBox && c.child == null) c else Reveal(order: order++, child: c),
  ];
}

/// A rupee amount that counts up to its value, and again when it changes.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, required this.style});
  final double value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) return Text(rupees(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: Motion.slow,
      curve: Motion.curve,
      // Screen readers get the final figure, not every step on the way.
      builder: (context, v, _) => Semantics(
        label: rupees(value),
        excludeSemantics: true,
        child: Text(v == value ? rupees(value) : rupees(v.round()), style: style),
      ),
    );
  }
}

/// A rounded progress bar that fills from empty to [value].
class AnimatedBar extends StatelessWidget {
  const AnimatedBar({
    super.key,
    required this.value,
    required this.color,
    required this.background,
    this.height = 6,
  });
  final double value;
  final Color color;
  final Color background;
  final double height;

  @override
  Widget build(BuildContext context) {
    final target = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: target),
        duration: Motion.reduced(context) ? Duration.zero : Motion.slow,
        curve: Motion.curve,
        builder: (context, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: height,
          backgroundColor: background,
          color: color,
          borderRadius: BorderRadius.circular(height / 2),
        ),
      ),
    );
  }
}

/// Shrinks its child a touch while it is pressed, so cards feel tappable.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child});
  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => setState(() => _down = true),
        onPointerUp: (_) => setState(() => _down = false),
        onPointerCancel: (_) => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down ? 0.98 : 1,
          duration: Motion.quick,
          curve: Motion.curve,
          child: widget.child,
        ),
      );
}

/// Rings that spread out from an icon while something is in progress.
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.icon, required this.color, this.size = 24});
  final IconData icon;
  final Color color;
  final double size;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) => Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            for (final shift in [0.0, 0.5])
              Builder(builder: (context) {
                final t = (_controller.value + shift) % 1;
                return Transform.scale(
                  scale: 1 + t * 1.4,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: widget.color.withValues(alpha: (1 - t) * 0.6), width: 1.5),
                    ),
                  ),
                );
              }),
            child!,
          ]),
          child: Icon(widget.icon, color: widget.color, size: widget.size),
        ),
      );
}

/// A scrolling screen whose items arrive one after another. Use it in place
/// of a ListView that is given its children directly.
class StaggerList extends StatelessWidget {
  const StaggerList({
    super.key,
    required this.children,
    this.padding,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
  });
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  @override
  Widget build(BuildContext context) => ListView(
        padding: padding,
        keyboardDismissBehavior: keyboardDismissBehavior,
        children: staggered(children),
      );
}
