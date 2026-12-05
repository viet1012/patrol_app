import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:chuphinh/shared/festival/festival_shapes.dart';
import 'package:chuphinh/shared/festival/festival_theme.dart';

/// Nền trang theo mùa lễ: gradient + hoạ tiết tĩnh + hạt chuyển động nhẹ.
///
/// Mọi hoạ tiết nằm SAU [child] và bỏ qua thao tác chạm, nên không che chữ.
/// Hạt cập nhật ~30fps trong RepaintBoundary riêng; tắt animation hệ thống
/// thì vẽ 1 khung tĩnh. Route bị che: TickerMode tự dừng ticker.
class FestivalBackdrop extends StatefulWidget {
  final Widget child;

  /// Nền dùng khi không có lễ.
  final List<Color> fallbackColors;
  final Alignment begin;
  final Alignment end;
  final FestivalTheme? theme;

  const FestivalBackdrop({
    super.key,
    required this.child,
    required this.fallbackColors,
    this.begin = Alignment.topLeft,
    this.end = Alignment.bottomRight,
    this.theme,
  });

  @override
  State<FestivalBackdrop> createState() => _FestivalBackdropState();
}

class _FestivalBackdropState extends State<FestivalBackdrop>
    with SingleTickerProviderStateMixin {
  static const _frameGap = Duration(milliseconds: 33);

  /// Khung tĩnh khi tắt animation: chọn thời điểm hạt đã rải đều màn hình.
  static const _staticSeconds = 37.0;

  final ValueNotifier<double> _clock = ValueNotifier<double>(_staticSeconds);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _lastTick = Duration.zero;
  double _base = _staticSeconds;

  late FestivalTheme _theme;
  late List<_Particle> _particles;
  late List<_Particle> _extras;

  @override
  void initState() {
    super.initState();
    _applyTheme();
  }

  @override
  void didUpdateWidget(covariant FestivalBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.theme != widget.theme) {
      _applyTheme();
      _syncTicker();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _applyTheme() {
    _theme = widget.theme ?? FestivalTheme.current;
    final rnd = math.Random(_theme.festival.index * 97 + 13);
    _particles = _Particle.generate(_theme.motif, rnd);
    _extras = _Particle.generateExtras(_theme.motif, rnd);
  }

  void _syncTicker() {
    final animate =
        _theme.motif != FestivalMotif.none &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate) {
      if (!_ticker.isActive) {
        _lastTick = Duration.zero;
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
      _base = _clock.value;
    }
  }

  void _onTick(Duration elapsed) {
    if (elapsed - _lastTick < _frameGap) return;
    _lastTick = elapsed;
    _clock.value = _base + elapsed.inMicroseconds / 1e6;
  }

  @override
  Widget build(BuildContext context) {
    final active = _theme.isActive;
    final colors = active ? _theme.background : widget.fallbackColors;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: widget.begin,
          end: widget.end,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (active)
            IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _DecorPainter(_theme)),
              ),
            ),
          if (active && _theme.motif != FestivalMotif.none)
            IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _ParticlePainter(
                    theme: _theme,
                    particles: _particles,
                    extras: _extras,
                    clock: _clock,
                  ),
                ),
              ),
            ),
          widget.child,
        ],
      ),
    );
  }
}

// ============================================================
// PARTICLES
// ============================================================

@immutable
class _Particle {
  final double x; // 0..1 theo chiều rộng
  final double phase; // 0..1
  final double speed; // px/s
  final double size; // px
  final double sway; // px
  final double swayFreq; // rad/s
  final double spin; // rad/s
  final double depth; // 0..1, xa -> gần
  final int variant;

  const _Particle({
    required this.x,
    required this.phase,
    required this.speed,
    required this.size,
    required this.sway,
    required this.swayFreq,
    required this.spin,
    required this.depth,
    required this.variant,
  });

  /// Số hạt cơ bản cho màn ~420px; màn rộng tăng tối đa 2.2 lần.
  static int baseCount(FestivalMotif motif) => switch (motif) {
    FestivalMotif.blossom => 14,
    FestivalMotif.snow => 34,
    FestivalMotif.lantern => 7,
    FestivalMotif.sparkle => 14,
    FestivalMotif.star => 12,
    FestivalMotif.petal => 14,
    FestivalMotif.none => 0,
  };

  static double _lerp(math.Random r, double a, double b) =>
      a + r.nextDouble() * (b - a);

  static List<_Particle> generate(FestivalMotif motif, math.Random r) {
    final n = (baseCount(motif) * 2.2).ceil();
    return List.generate(n, (_) {
      final depth = r.nextDouble();
      return switch (motif) {
        FestivalMotif.blossom => _Particle(
          x: r.nextDouble(),
          phase: r.nextDouble(),
          speed: _lerp(r, 14, 30) * (.6 + .4 * depth),
          size: _lerp(r, 4.5, 9) * (.7 + .3 * depth),
          sway: _lerp(r, 14, 34),
          swayFreq: _lerp(r, .35, .8),
          spin: _lerp(r, -.9, .9),
          depth: depth,
          variant: r.nextInt(100),
        ),
        FestivalMotif.snow => _Particle(
          x: r.nextDouble(),
          phase: r.nextDouble(),
          speed: _lerp(r, 14, 36) * (.5 + .5 * depth),
          size: _lerp(r, .9, 2.6) * (.6 + .4 * depth),
          sway: _lerp(r, 8, 22),
          swayFreq: _lerp(r, .3, .9),
          spin: _lerp(r, -.4, .4),
          depth: depth,
          variant: r.nextInt(100),
        ),
        FestivalMotif.lantern => _Particle(
          x: _lerp(r, .05, .95),
          phase: r.nextDouble(),
          speed: _lerp(r, 7, 14) * (.6 + .4 * depth),
          size: _lerp(r, 9, 17) * (.65 + .35 * depth),
          sway: _lerp(r, 6, 16),
          swayFreq: _lerp(r, .25, .55),
          spin: 0,
          depth: depth,
          variant: r.nextInt(100),
        ),
        FestivalMotif.sparkle => _Particle(
          x: r.nextDouble(),
          phase: r.nextDouble(),
          speed: _lerp(r, .6, 1.4),
          size: _lerp(r, 3, 7),
          sway: 0,
          swayFreq: 0,
          spin: 0,
          depth: depth,
          variant: r.nextInt(100),
        ),
        FestivalMotif.star => _Particle(
          x: r.nextDouble(),
          phase: r.nextDouble(),
          speed: _lerp(r, 6, 13),
          size: _lerp(r, 2.4, 5.5) * (.7 + .3 * depth),
          sway: _lerp(r, 4, 12),
          swayFreq: _lerp(r, .2, .5),
          spin: _lerp(r, -.3, .3),
          depth: depth,
          variant: r.nextInt(100),
        ),
        FestivalMotif.petal => _Particle(
          x: r.nextDouble(),
          phase: r.nextDouble(),
          speed: _lerp(r, 13, 26) * (.6 + .4 * depth),
          size: _lerp(r, 4, 7.5) * (.7 + .3 * depth),
          sway: _lerp(r, 14, 30),
          swayFreq: _lerp(r, .35, .75),
          spin: _lerp(r, -.8, .8),
          depth: depth,
          variant: r.nextInt(100),
        ),
        FestivalMotif.none => const _Particle(
          x: 0,
          phase: 0,
          speed: 0,
          size: 0,
          sway: 0,
          swayFreq: 0,
          spin: 0,
          depth: 0,
          variant: 0,
        ),
      };
    }, growable: false);
  }

  /// Lớp phụ: sao lấp lánh đêm Trung Thu, giấy kim tuyến đêm Giao thừa.
  static List<_Particle> generateExtras(FestivalMotif motif, math.Random r) {
    if (motif == FestivalMotif.lantern) {
      return List.generate(
        18,
        (_) => _Particle(
          x: r.nextDouble(),
          phase: r.nextDouble() * .5,
          speed: 0,
          size: _lerp(r, .6, 1.5),
          sway: 0,
          swayFreq: _lerp(r, .6, 1.6),
          spin: r.nextDouble() * 6.28,
          depth: r.nextDouble(),
          variant: 0,
        ),
        growable: false,
      );
    }
    if (motif == FestivalMotif.sparkle) {
      return List.generate(
        24,
        (_) => _Particle(
          x: r.nextDouble(),
          phase: r.nextDouble(),
          speed: _lerp(r, 12, 24),
          size: _lerp(r, 2.2, 3.6),
          sway: _lerp(r, 8, 18),
          swayFreq: _lerp(r, .4, .9),
          spin: _lerp(r, 1.2, 2.6),
          depth: r.nextDouble(),
          variant: r.nextInt(4),
        ),
        growable: false,
      );
    }
    return const [];
  }
}

class _ParticlePainter extends CustomPainter {
  final FestivalTheme theme;
  final List<_Particle> particles;
  final List<_Particle> extras;
  final ValueListenable<double> clock;

  _ParticlePainter({
    required this.theme,
    required this.particles,
    required this.extras,
    required this.clock,
  }) : super(repaint: clock);

  static const _margin = 36.0;
  static const _tau = math.pi * 2;

  static const _mai = [Color(0xFFFFD54F), Color(0xFFFFC62E), Color(0xFFFFE082)];
  static const _dao = [Color(0xFFF8BBD0), Color(0xFFF48FB1)];
  static const _lanternColors = [
    Color(0xFFE53935),
    Color(0xFFFF7043),
    Color(0xFFFFA000),
    Color(0xFFD81B60),
  ];
  static const _petals = [
    Color(0xFFF8BBD0),
    Color(0xFFF48FB1),
    Color(0xFFFFCDD2),
    Color(0xFFF06292),
  ];
  static const _confetti = [
    Color(0xFFFFE08A),
    Color(0xFFFF9EC4),
    Color(0xFF9FE6FF),
    Color(0xFFFFFFFF),
  ];

  int _count(Size size) => math.min(
    particles.length,
    (_Particle.baseCount(theme.motif) * (size.width / 420).clamp(1.0, 2.2))
        .round(),
  );

  Offset _drift(_Particle p, Size size, double t, {bool rise = false}) {
    final span = size.height + _margin * 2;
    final travel = (p.phase * span + t * p.speed) % span;
    final y = rise ? size.height + _margin - travel : travel - _margin;
    final x =
        p.x * size.width + math.sin(t * p.swayFreq + p.phase * _tau) * p.sway;
    return Offset(x, y);
  }

  /// Mờ dần ở mép trên/dưới để hạt không "bật" ra.
  double _edgeFade(double y, Size size) {
    final band = size.height * .12;
    if (band <= 0) return 1;
    return (math.min(y + _margin, size.height + _margin - y) / band).clamp(
      0.0,
      1.0,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = clock.value;
    final n = _count(size);

    switch (theme.motif) {
      case FestivalMotif.blossom:
        _paintBlossoms(canvas, size, t, n);
      case FestivalMotif.snow:
        _paintSnow(canvas, size, t, n);
      case FestivalMotif.lantern:
        _paintLanterns(canvas, size, t, n);
      case FestivalMotif.sparkle:
        _paintSparkles(canvas, size, t, n);
      case FestivalMotif.star:
        _paintStars(canvas, size, t, n);
      case FestivalMotif.petal:
        _paintPetals(canvas, size, t, n, _petals);
      case FestivalMotif.none:
        break;
    }
  }

  void _paintBlossoms(Canvas c, Size size, double t, int n) {
    for (var i = 0; i < n; i++) {
      final p = particles[i];
      final o = _drift(p, size, t);
      final alpha = (.45 + .45 * p.depth) * _edgeFade(o.dy, size);
      if (alpha <= .01) continue;

      final isMai = p.variant < 72;
      final palette = isMai ? _mai : _dao;
      final color = palette[p.variant % palette.length];

      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(p.spin * t + p.phase * _tau);
      if (p.variant % 5 < 2) {
        FestivalShapes.blossom(
          c,
          p.size,
          color,
          isMai ? const Color(0xFFE67E22) : const Color(0xFFC2185B),
          alpha,
        );
      } else {
        // Cánh rơi lật nghiêng: co theo trục x.
        final flip =
            .3 + .7 * math.cos(t * (1.1 + p.spin.abs()) + p.phase * _tau).abs();
        c.scale(flip, 1);
        FestivalShapes.unit(
          c,
          FestivalShapes.petal,
          p.size * .62,
          color,
          alpha,
        );
      }
      c.restore();
    }
  }

  void _paintPetals(Canvas c, Size size, double t, int n, List<Color> palette) {
    for (var i = 0; i < n; i++) {
      final p = particles[i];
      final o = _drift(p, size, t);
      final alpha = (.4 + .45 * p.depth) * _edgeFade(o.dy, size);
      if (alpha <= .01) continue;
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(p.spin * t + p.phase * _tau);
      final flip =
          .3 + .7 * math.cos(t * (1 + p.spin.abs()) + p.phase * _tau).abs();
      c.scale(flip, 1);
      FestivalShapes.unit(
        c,
        FestivalShapes.petal,
        p.size,
        palette[p.variant % palette.length],
        alpha,
      );
      c.restore();
    }
  }

  static final Paint _dot = Paint()..isAntiAlias = true;

  void _paintSnow(Canvas c, Size size, double t, int n) {
    for (var i = 0; i < n; i++) {
      final p = particles[i];
      final o = _drift(p, size, t);
      final alpha = (.3 + .55 * p.depth) * _edgeFade(o.dy, size);
      if (alpha <= .01) continue;
      if (p.variant < 12) {
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(p.spin * t);
        FestivalShapes.snowflake(c, p.size * 2.6, theme.accent, alpha * .8);
        c.restore();
      } else {
        _dot.color = theme.accent.withValues(alpha: alpha);
        c.drawCircle(o, p.size, _dot);
      }
    }
  }

  void _paintLanterns(Canvas c, Size size, double t, int n) {
    // Sao đêm lấp lánh ở nửa trên.
    for (final s in extras) {
      final tw = .5 + .5 * math.sin(t * s.swayFreq + s.spin);
      _dot.color = const Color(
        0xFFFFF4D6,
      ).withValues(alpha: .12 + .5 * tw * (.4 + .6 * s.depth));
      c.drawCircle(
        Offset(s.x * size.width, s.phase * size.height * .9),
        s.size,
        _dot,
      );
    }

    for (var i = 0; i < n; i++) {
      final p = particles[i];
      final o = _drift(p, size, t, rise: true);
      final alpha = (.5 + .45 * p.depth) * _edgeFade(o.dy, size);
      if (alpha <= .01) continue;
      final color = _lanternColors[p.variant % _lanternColors.length];
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(math.sin(t * p.swayFreq * 1.6 + p.phase * _tau) * .12);
      if (p.variant < 40) {
        FestivalShapes.starLantern(
          c,
          p.size * 1.15,
          color,
          theme.accent,
          alpha,
        );
      } else {
        FestivalShapes.lantern(c, p.size, color, theme.accent, alpha);
      }
      c.restore();
    }
  }

  void _paintSparkles(Canvas c, Size size, double t, int n) {
    // Giấy kim tuyến rơi.
    final confettiN = math.min(extras.length, (n * 1.2).round());
    for (var i = 0; i < confettiN; i++) {
      final p = extras[i];
      final o = _drift(p, size, t);
      final alpha = (.35 + .4 * p.depth) * _edgeFade(o.dy, size);
      if (alpha <= .01) continue;
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(p.phase * _tau + t * .6);
      c.scale(math.cos(t * p.spin + p.phase * _tau), 1);
      _dot.color = _confetti[p.variant].withValues(alpha: alpha);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 1.9,
          ),
          const Radius.circular(1),
        ),
        _dot,
      );
      c.restore();
    }

    // Lấp lánh tại chỗ: chỉ hiện ở nửa dương của sóng sin.
    for (var i = 0; i < n; i++) {
      final p = particles[i];
      final s = math.sin(t * p.speed + p.phase * _tau);
      if (s <= 0) continue;
      final o = Offset(p.x * size.width, ((p.phase * 7.31) % 1) * size.height);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(p.phase);
      FestivalShapes.unit(
        c,
        FestivalShapes.sparkle4,
        p.size * (.4 + .6 * s),
        p.variant.isEven ? theme.accent : Colors.white,
        .75 * s,
      );
      c.restore();
    }
  }

  void _paintStars(Canvas c, Size size, double t, int n) {
    for (var i = 0; i < n; i++) {
      final p = particles[i];
      final o = _drift(p, size, t, rise: true);
      final tw = .55 + .45 * math.sin(t * 1.3 + p.phase * _tau);
      final alpha = (.35 + .45 * p.depth) * tw * _edgeFade(o.dy, size);
      if (alpha <= .01) continue;
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(p.spin * t);
      _dot.color = theme.accent.withValues(alpha: alpha * .18);
      c.drawCircle(Offset.zero, p.size * 2.2, _dot);
      FestivalShapes.unit(c, FestivalShapes.star5, p.size, theme.accent, alpha);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter old) =>
      old.theme != theme || old.particles != particles || old.extras != extras;
}

// ============================================================
// STATIC DECOR
// ============================================================

class _DecorPainter extends CustomPainter {
  final FestivalTheme theme;

  _DecorPainter(this.theme);

  static final Paint _fill = Paint()..isAntiAlias = true;

  void _glow(
    Canvas c,
    Offset center,
    double radius,
    Color color,
    double alpha,
  ) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    c.drawCircle(center, radius, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;

    switch (theme.festival) {
      case Festival.tet:
        _glow(
          canvas,
          Offset(w * .92, h * .06),
          math.max(w, h) * .45,
          theme.accent,
          .10,
        );
        _glow(
          canvas,
          Offset(0, h),
          math.max(w, h) * .5,
          const Color(0xFFE53935),
          .10,
        );
        _paintMaiBranch(canvas, size);
      case Festival.midAutumn:
        _paintMoon(canvas, size);
      case Festival.christmas:
        // Ánh nến vàng góc trên + chút xanh lá thông góc dưới cho cân màu.
        _glow(canvas, Offset(w / 2, 0), math.max(w, h) * .45, const Color(0xFF9A2A38), .22);
        _glow(canvas, Offset(w * .9, 0), math.max(w, h) * .4, theme.accentDeep, .07);
        _glow(canvas, Offset(0, h), math.max(w, h) * .4, const Color(0xFF2E6B4A), .10);
        _paintSnowDrift(canvas, size);
      case Festival.newYear:
        _glow(
          canvas,
          Offset(w / 2, 0),
          math.max(w, h) * .55,
          theme.accent,
          .07,
        );
        _paintBurst(canvas, Offset(w * .14, h * .2), 44, theme.accent);
        _paintBurst(canvas, Offset(w * .86, h * .34), 32, theme.accentDeep);
        _paintBurst(canvas, Offset(w * .7, h * .1), 22, Colors.white);
      case Festival.reunification:
      case Festival.nationalDay:
        _glow(
          canvas,
          Offset(w / 2, 0),
          math.max(w, h) * .55,
          const Color(0xFFE53935),
          .14,
        );
        final b = (w * .55).clamp(170.0, 320.0);
        canvas.save();
        canvas.translate(w - b * .32, h - 90 - b * .3);
        canvas.rotate(-.18);
        FestivalShapes.unit(
          canvas,
          FestivalShapes.star5,
          b * .5,
          theme.accent,
          .06,
        );
        canvas.restore();
      case Festival.womenDayMar:
      case Festival.womenDayOct:
        _glow(
          canvas,
          Offset(0, h),
          math.max(w, h) * .55,
          theme.accentDeep,
          .12,
        );
        _glow(canvas, Offset(w, 0), math.max(w, h) * .4, theme.accent, .07);
        final b = (w * .5).clamp(160.0, 300.0);
        canvas.save();
        canvas.translate(w - b * .25, h - 90 - b * .25);
        canvas.rotate(.3);
        FestivalShapes.blossom(
          canvas,
          b * .42,
          theme.accent,
          theme.accentDeep,
          .06,
        );
        canvas.restore();
      case Festival.none:
        break;
    }
  }

  /// Cành mai góc dưới phải, phía trên hàng nút đáy.
  void _paintMaiBranch(Canvas c, Size size) {
    final b = (size.width * .55).clamp(170.0, 270.0);
    final left = size.width - b;
    final top = size.height - 78 - b * .72;
    Offset o(double x, double y) => Offset(left + x * b, top + y * b);

    final wood = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF6B3E1F).withValues(alpha: .85);

    Path curve(Offset a, Offset c1, Offset c2, Offset e) => Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, e.dx, e.dy);
    Path quad(Offset a, Offset c1, Offset e) => Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(c1.dx, c1.dy, e.dx, e.dy);

    c.drawPath(
      curve(o(1.05, .6), o(.86, .58), o(.66, .45), o(.36, .34)),
      wood..strokeWidth = b * .016,
    );
    wood.strokeWidth = b * .01;
    c.drawPath(quad(o(.8, .54), o(.71, .64), o(.55, .67)), wood);
    c.drawPath(quad(o(.6, .42), o(.58, .27), o(.5, .14)), wood);
    wood.strokeWidth = b * .007;
    c.drawPath(quad(o(.46, .37), o(.4, .43), o(.31, .45)), wood);
    c.drawPath(quad(o(.92, .58), o(.9, .5), o(.84, .45)), wood);

    // Lá non.
    const leafColor = Color(0xFF8BC34A);
    for (final l in const [
      [.53, .2, -.6],
      [.63, .63, 2.2],
      [.42, .39, 1.9],
      [.86, .49, -.9],
      [.7, .45, -.4],
    ]) {
      c.save();
      c.translate(o(l[0], l[1]).dx, o(l[0], l[1]).dy);
      c.rotate(l[2]);
      FestivalShapes.unit(c, FestivalShapes.petal, b * .022, leafColor, .75);
      c.restore();
    }

    // Nụ.
    for (final bud in const [
      [.44, .31],
      [.48, .2],
      [.62, .66],
      [.76, .5],
      [.35, .46],
      [.88, .46],
    ]) {
      _fill.color = const Color(0xFFFFC62E).withValues(alpha: .9);
      c.drawCircle(o(bud[0], bud[1]), b * .011, _fill);
    }

    // Hoa.
    var i = 0;
    for (final f in const [
      [.36, .34, 1.0],
      [.5, .14, .9],
      [.55, .67, .95],
      [.66, .45, .8],
      [.84, .565, .85],
      [.31, .45, .7],
      [.55, .25, .72],
      [.72, .6, .75],
      [.97, .595, .62],
    ]) {
      c.save();
      final p = o(f[0], f[1]);
      c.translate(p.dx, p.dy);
      c.rotate(i++ * .7);
      FestivalShapes.blossom(
        c,
        b * .045 * f[2],
        const Color(0xFFFFD54F),
        const Color(0xFFE67E22),
        .92,
      );
      c.restore();
    }
  }

  void _paintMoon(Canvas c, Size size) {
    final r = (size.width * .08).clamp(26.0, 46.0);
    final center = Offset(size.width - r * 2.1, size.height * .17);
    _glow(c, center, r * 4.5, theme.accent, .12);
    _glow(c, center, r * 2, const Color(0xFFFFF3C4), .16);

    final disk = Paint()
      ..isAntiAlias = true
      ..shader = const RadialGradient(
        center: Alignment(-.3, -.35),
        colors: [Color(0xFFFFFBE6), Color(0xFFFFE7A3), Color(0xFFF6C66B)],
        stops: [0, .6, 1],
      ).createShader(Rect.fromCircle(center: center, radius: r));
    c.drawCircle(center, r, disk);

    _fill.color = const Color(0xFFB98A3E).withValues(alpha: .13);
    c.drawCircle(center + Offset(r * .3, r * .1), r * .22, _fill);
    c.drawCircle(center + Offset(-r * .25, r * .38), r * .14, _fill);
    c.drawCircle(center + Offset(-r * .1, -r * .35), r * .1, _fill);

    // Dải mây mảnh vắt ngang trăng.
    _fill.color = theme.background[1].withValues(alpha: .7);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center + Offset(-r * .2, r * .55),
          width: r * 2.6,
          height: r * .22,
        ),
        Radius.circular(r),
      ),
      _fill,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center + Offset(r * .55, r * .82),
          width: r * 1.8,
          height: r * .16,
        ),
        Radius.circular(r),
      ),
      _fill,
    );
  }

  void _paintSnowDrift(Canvas c, Size size) {
    final w = size.width;
    final h = size.height;
    Path wave(double base, double amp, int shift) {
      final p = Path()..moveTo(0, h);
      p.lineTo(0, h - base);
      const steps = 4;
      for (var i = 0; i < steps; i++) {
        final x0 = w * i / steps;
        final x1 = w * (i + 1) / steps;
        final up = (i + shift).isEven ? -amp : amp;
        p.quadraticBezierTo((x0 + x1) / 2, h - base + up, x1, h - base);
      }
      return p
        ..lineTo(w, h)
        ..close();
    }

    _fill.color = theme.accent.withValues(alpha: .025);
    c.drawPath(wave(46, 14, 0), _fill);
    _fill.color = theme.accent.withValues(alpha: .04);
    c.drawPath(wave(26, 10, 1), _fill);
  }

  void _paintBurst(Canvas c, Offset center, double r, Color color) {
    const rays = 14;
    for (var i = 0; i < rays; i++) {
      final a = i * math.pi * 2 / rays;
      final dir = Offset(math.cos(a), math.sin(a));
      for (var k = 1; k <= 3; k++) {
        _fill.color = color.withValues(alpha: .2 - k * .045);
        c.drawCircle(center + dir * (r * k / 3), 1.6 - k * .3, _fill);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DecorPainter old) => old.theme != theme;
}
