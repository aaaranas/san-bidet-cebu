import 'package:flutter/physics.dart';

import '../core/ui.dart';

/// Movement comes from springs, not fixed curves, so everything has weight and
/// can be interrupted. All of it is skipped under "reduce motion".
abstract final class Springs {
  static final soft = SpringDescription.withDampingRatio(
      mass: 1, stiffness: 170, ratio: 0.78);
  static final snappy = SpringDescription.withDampingRatio(
      mass: 1, stiffness: 520, ratio: 0.62);
}

class _Delayed extends Simulation {
  _Delayed(this.inner, this.delay);

  final Simulation inner;
  final double delay;

  @override
  double x(double time) => inner.x(time < delay ? 0 : time - delay);
  @override
  double dx(double time) => inner.dx(time < delay ? 0 : time - delay);
  @override
  bool isDone(double time) => time >= delay && inner.isDone(time - delay);
}

/// Rises into place when first shown. [order] staggers a group.
class SpringIn extends StatefulWidget {
  const SpringIn({
    super.key,
    required this.child,
    this.order = 0,
    this.once,
    this.from = const Offset(0, 26),
    this.scale = 0.96,
  });

  final Widget child;
  final int order;

  /// Identifies the content, so scrolling away and back does not replay it.
  final String? once;
  final Offset from;
  final double scale;

  @override
  State<SpringIn> createState() => _SpringInState();
}

class _SpringInState extends State<SpringIn>
    with SingleTickerProviderStateMixin {
  static final _seen = <String>{};

  late final _c = AnimationController.unbounded(vsync: this);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final id = widget.once;
    final fresh = id == null || _seen.add(id);
    if (!fresh || context.motion() == Duration.zero) {
      _c.value = 1;
    } else {
      _c.animateWith(_Delayed(
        SpringSimulation(Springs.soft, 0, 1, 0,
            tolerance: const Tolerance(distance: 0.002, velocity: 0.02)),
        widget.order.clamp(0, 8) * 0.055,
      ));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) => Opacity(
          opacity: _c.value.clamp(0, 1),
          child: Transform.translate(
            offset: widget.from * (1 - _c.value),
            child: Transform.scale(
              scale: widget.scale + (1 - widget.scale) * _c.value,
              child: child,
            ),
          ),
        ),
      );
}

/// Gives under a finger and springs back. Wrap anything tappable.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.depth = 0.035});

  final Widget child;
  final double depth;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController.unbounded(vsync: this);

  void _to(double target) {
    if (context.motion() == Duration.zero) return;
    _c.animateWith(SpringSimulation(Springs.snappy, _c.value, target, _c.velocity,
        tolerance: const Tolerance(distance: 0.005, velocity: 0.05)));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _to(1),
        onPointerUp: (_) => _to(0),
        onPointerCancel: (_) => _to(0),
        child: AnimatedBuilder(
          animation: _c,
          child: widget.child,
          builder: (_, child) => Transform.scale(
            scale: 1 - widget.depth * _c.value,
            child: child,
          ),
        ),
      );
}

/// Counts to its value, and from the old one to the new when it changes.
class RollingNumber extends StatelessWidget {
  const RollingNumber(this.value, {super.key, this.decimals = 0, this.style});

  final double value;
  final int decimals;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Semantics(
        label: value.toStringAsFixed(decimals),
        excludeSemantics: true,
        child: TweenAnimationBuilder(
          tween: Tween(begin: 0.0, end: value),
          duration: context.motion(900),
          curve: Curves.easeOutQuart,
          builder: (_, v, __) => Text(
            v.toStringAsFixed(decimals),
            style: style?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      );
}

/// New pages lift in over the old one, which sinks back slightly.
class LiftPageTransitions extends PageTransitionsBuilder {
  const LiftPageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (context.motion() == Duration.zero) return child;
    final enter = CurvedAnimation(
      parent: animation,
      curve: const Cubic(0.16, 1, 0.3, 1),
      reverseCurve: Curves.easeInCubic,
    );
    final sink =
        CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic);
    return ScaleTransition(
      scale: Tween(begin: 1.0, end: 0.96).animate(sink),
      child: FadeTransition(
        opacity: CurvedAnimation(
            parent: animation, curve: const Interval(0, 0.45)),
        child: SlideTransition(
          position:
              Tween(begin: const Offset(0, 0.07), end: Offset.zero).animate(enter),
          child: child,
        ),
      ),
    );
  }
}
