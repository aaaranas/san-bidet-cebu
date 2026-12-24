import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';

import '../core/ui.dart';

/// The app's signature material: water, drawn on the GPU by the two programs
/// in `shaders/`.
///
/// It costs power to move, so except where [Pool.ambient] is set it comes to
/// rest a few seconds after anyone last touched it. "Reduce motion" shows a
/// still picture, and a device that cannot run shaders gets a plain gradient.
abstract final class Water {
  static ui.FragmentProgram? _pool, _orb;

  /// The person's choice to stop ambient water, for this visit.
  static final paused = ValueNotifier(false);

  static Future<void> load() async {
    try {
      final (pool, orb) = await (
        ui.FragmentProgram.fromAsset('shaders/pool.frag'),
        ui.FragmentProgram.fromAsset('shaders/orb.frag'),
      ).wait;
      _pool = pool;
      _orb = orb;
    } catch (e) {
      debugPrint('Water shaders unavailable: $e');
    }
  }
}

class _Frame extends ChangeNotifier {
  void tick() => notifyListeners();
}

/// Rippling pool water that answers to touch, with [child] on top.
class Pool extends StatefulWidget {
  const Pool({super.key, required this.child, this.ambient = false, this.scrim});

  final Widget child;

  /// Keeps moving. Show a [PoolPauseButton] with it.
  final bool ambient;

  /// Drawn between the water and the child, to keep text readable.
  final Gradient? scrim;

  @override
  State<Pool> createState() => _PoolState();
}

class _PoolState extends State<Pool> with SingleTickerProviderStateMixin {
  static const _calmAfter = 4.0;

  final _frame = _Frame();
  final _drops = List.filled(4, (at: Offset.zero, born: -99.0));
  late final Ticker _ticker = createTicker(_tick);
  ui.FragmentShader? _shader;
  Duration _last = Duration.zero;
  double _time = 7;
  double _awake = _calmAfter;
  int _next = 0;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _shader = Water._pool?.fragmentShader();
    if (widget.ambient) Water.paused.addListener(_wake);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = context.motion() == Duration.zero;
    _still ? _ticker.stop() : _wake();
  }

  @override
  void dispose() {
    Water.paused.removeListener(_wake);
    _ticker.dispose();
    _shader?.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _wake() {
    _awake = _calmAfter;
    if (_still || _shader == null || _ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    // A long gap means the page was hidden, not that time should jump.
    final dt = math.min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;
    if (!widget.ambient || Water.paused.value) _awake -= dt;
    if (_awake <= 0) _ticker.stop();
    _time += dt * (_awake / 1.5).clamp(0.0, 1.0);
    _frame.tick();
  }

  void _drop(Offset at) {
    _drops[_next] = (at: at, born: _time);
    _next = (_next + 1) % _drops.length;
    _wake();
  }

  Offset _lastTrail = Offset.zero;

  void _trail(Offset at) {
    if ((at - _lastTrail).distance < 46) return;
    _lastTrail = at;
    _drop(at);
  }

  @override
  Widget build(BuildContext context) {
    final night = Theme.of(context).brightness == Brightness.dark;
    return Listener(
      onPointerDown: (e) => _drop(e.localPosition),
      onPointerMove: (e) => _trail(e.localPosition),
      onPointerHover: (e) => _trail(e.localPosition),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _PoolPainter(this, night)),
            ),
          ),
          if (widget.scrim != null)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: widget.scrim),
              ),
            ),
          widget.child,
        ],
      ),
    );
  }
}

class _PoolPainter extends CustomPainter {
  _PoolPainter(this.pool, this.night) : super(repaint: pool._frame);

  final _PoolState pool;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final shader = pool._shader;
    if (shader == null) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: night
                ? const [Color(0xFF0D3B42), Color(0xFF06242B)]
                : const [Color(0xFF3FA6A4), Color(0xFF0D6E74)],
          ).createShader(rect),
      );
      return;
    }
    var i = 0;
    void set(double v) => shader.setFloat(i++, v);
    set(size.width);
    set(size.height);
    set(pool._time);
    set(night ? 1 : 0);
    for (final d in pool._drops) {
      final age = pool._time - d.born;
      set(d.at.dx);
      set(d.at.dy);
      set(age);
      set(age < 4 ? 1 : 0);
    }
    canvas.drawRect(rect, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_PoolPainter old) => old.night != night;
}

/// Anything that moves by itself for long needs a way to stop it.
class PoolPauseButton extends StatelessWidget {
  const PoolPauseButton({super.key});

  @override
  Widget build(BuildContext context) => context.motion() == Duration.zero
      ? const SizedBox.shrink()
      : ValueListenableBuilder(
          valueListenable: Water.paused,
          builder: (_, paused, __) => IconButton(
            tooltip: paused ? 'Move the water' : 'Still the water',
            style: IconButton.styleFrom(
              backgroundColor: const Color(0x99042B30),
              foregroundColor: Colors.white,
            ),
            icon: Icon(paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
            onPressed: () => Water.paused.value = !paused,
          ),
        );
}

/// The main action on a screen, made of water.
class WaterButton extends StatelessWidget {
  const WaterButton({super.key, required this.child});

  /// A button. Its own fill is replaced by the water.
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(Radii.lg),
        child: Pool(
          scrim: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xA3034A44), Color(0xBF033F3A)],
          ),
          child: FilledButtonTheme(
            data: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.transparent,
                disabledForegroundColor: Colors.white,
                shadowColor: Colors.transparent,
                minimumSize: const Size(48, 56),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: context.texts.titleMedium,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.lg),
                ),
              ),
            ),
            child: child,
          ),
        ),
      );
}

/// A glass ball filled in proportion to a score. Decorative: always put the
/// figure next to it.
class WaterOrb extends StatefulWidget {
  const WaterOrb({super.key, required this.level, this.size = 112});

  /// 0 to 1.
  final double level;
  final double size;

  @override
  State<WaterOrb> createState() => _WaterOrbState();
}

class _WaterOrbState extends State<WaterOrb>
    with SingleTickerProviderStateMixin {
  final _frame = _Frame();
  late final Ticker _ticker = createTicker(_tick);
  ui.FragmentShader? _shader;
  Duration _last = Duration.zero;
  bool _still = false;

  // Three damped springs: how full, and the lean in each direction.
  double _time = 0, _stir = 0;
  double _level = 0, _levelV = 0;
  Offset _tilt = Offset.zero, _tiltV = Offset.zero;

  @override
  void initState() {
    super.initState();
    _shader = Water._orb?.fragmentShader();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = context.motion() == Duration.zero;
    if (_still) {
      _ticker.stop();
      _level = widget.level;
      _stir = 0;
      _tilt = Offset.zero;
    } else {
      _disturb(const Offset(1.6, 0.8), 1);
    }
  }

  @override
  void didUpdateWidget(WaterOrb old) {
    super.didUpdateWidget(old);
    if (old.level == widget.level) return;
    if (_still) {
      _level = widget.level;
      _frame.tick();
    } else {
      final up = widget.level > old.level ? 1.0 : -1.0;
      _disturb(Offset(1.3 * up, 0.7), 0.8);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _disturb(Offset push, double stir) {
    if (_still) return;
    _tiltV += push;
    _stir = math.min(1, _stir + stir);
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, 0.033);
    _last = now;
    _time += dt;
    _levelV += ((widget.level - _level) * 42 - _levelV * 7) * dt;
    _level += _levelV * dt;
    _tiltV += (_tilt * -58 - _tiltV * 1.9) * dt;
    _tilt += _tiltV * dt;
    _stir *= math.exp(-0.85 * dt);
    if (_stir < 0.015 && (_level - widget.level).abs() < 0.002) {
      _stir = 0;
      _tilt = _tiltV = Offset.zero;
      _ticker.stop();
    }
    _frame.tick();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: MouseRegion(
          onEnter: (_) => _disturb(const Offset(1, 0.4), 0.5),
          child: GestureDetector(
            onTapDown: (d) => _disturb(
              Offset(d.localPosition.dx < widget.size / 2 ? 2.4 : -2.4, 1),
              1,
            ),
            onHorizontalDragUpdate: (d) =>
                _disturb(Offset(-d.delta.dx * 0.09, 0), 0.06),
            child: SizedBox(
              width: widget.size,
              height: widget.size * 1.1,
              child: CustomPaint(
                painter: _OrbPainter(
                  this,
                  Theme.of(context).brightness == Brightness.dark,
                  MediaQuery.devicePixelRatioOf(context),
                ),
              ),
            ),
          ),
        ),
      );
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.orb, this.night, this.dpr) : super(repaint: orb._frame);

  final _WaterOrbState orb;
  final bool night;
  final double dpr;

  @override
  void paint(Canvas canvas, Size size) {
    final d = size.width;
    // Shadow on the page, with the glow of light that came through the water.
    final foot = Rect.fromCenter(
        center: Offset(d / 2, d * 1.01), width: d * 0.72, height: d * 0.13);
    canvas
      ..drawOval(
        foot,
        Paint()
          ..color = Colors.black.withValues(alpha: night ? 0.55 : 0.24)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, d * 0.045),
      )
      ..drawOval(
        foot.deflate(d * 0.035).shift(Offset(d * 0.05, 0)),
        Paint()
          ..color = const Color(0xFF52D6C4).withValues(alpha: 0.45 * orb._level)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, d * 0.03),
      );

    final ball = Offset.zero & Size.square(d);
    final shader = orb._shader;
    if (shader == null) {
      canvas
        ..save()
        ..clipPath(Path()..addOval(ball))
        ..drawRect(ball, Paint()..color = const Color(0x332A9D95))
        ..drawRect(
          Rect.fromLTRB(0, d * (1 - orb._level), d, d),
          Paint()..color = const Color(0xFF2A9D95),
        )
        ..restore();
      return;
    }
    var i = 0;
    for (final v in [
      d, d, orb._time, orb._level.clamp(0.0, 1.0), //
      orb._tilt.dx, orb._tilt.dy, orb._stir, night ? 1.0 : 0.0, 2 / (d * dpr),
    ]) {
      shader.setFloat(i++, v);
    }
    canvas.drawRect(ball, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.night != night || old.dpr != dpr;
}
