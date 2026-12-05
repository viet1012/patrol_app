import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:chuphinh/shared/festival/festival_shapes.dart';
import 'package:chuphinh/shared/festival/festival_theme.dart';

/// Dải câu chúc mảnh: viền ánh kim, chữ serif nghiêng, 2 hoạ tiết nhỏ 2 bên.
/// Không có lễ -> không chiếm chỗ.
class FestivalGreeting extends StatelessWidget {
  final FestivalTheme? theme;

  const FestivalGreeting({super.key, this.theme});

  @override
  Widget build(BuildContext context) {
    final t = theme ?? FestivalTheme.current;
    if (!t.isActive) return const SizedBox.shrink();

    final lang = Localizations.localeOf(context).languageCode;
    final text = t.greeting(lang);
    final style = lang == 'ja'
        ? GoogleFonts.notoSerifJp(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          )
        : GoogleFonts.playfairDisplay(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            fontStyle: FontStyle.italic,
            letterSpacing: .4,
          );

    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: LinearGradient(
          colors: [
            t.accent.withValues(alpha: .14),
            Colors.black.withValues(alpha: .12),
            t.accent.withValues(alpha: .14),
          ],
        ),
        border: Border.all(color: t.accent.withValues(alpha: .42), width: .8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Glyph(theme: t),
          const SizedBox(width: 10),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) => LinearGradient(
                  colors: [t.accent, Colors.white, t.accentDeep],
                  stops: const [0, .5, 1],
                ).createShader(bounds),
                child: Text(
                  text,
                  maxLines: 1,
                  style: style.copyWith(color: Colors.white),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          _Glyph(theme: t),
        ],
      ),
    );

    if (MediaQuery.disableAnimationsOf(context)) return pill;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      child: pill,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, (1 - v) * -6),
          child: child,
        ),
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  final FestivalTheme theme;

  const _Glyph({required this.theme});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size.square(12), painter: _GlyphPainter(theme));
}

class _GlyphPainter extends CustomPainter {
  final FestivalTheme theme;

  _GlyphPainter(this.theme);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    canvas.translate(size.width / 2, size.height / 2);
    switch (theme.motif) {
      case FestivalMotif.blossom:
        FestivalShapes.blossom(
          canvas,
          r,
          const Color(0xFFFFD54F),
          const Color(0xFFE67E22),
          1,
        );
      case FestivalMotif.petal:
        FestivalShapes.blossom(canvas, r, theme.accent, theme.accentDeep, 1);
      case FestivalMotif.snow:
        FestivalShapes.snowflake(canvas, r, theme.accent, .95);
      case FestivalMotif.lantern:
      case FestivalMotif.star:
        FestivalShapes.unit(canvas, FestivalShapes.star5, r, theme.accent, 1);
      case FestivalMotif.sparkle:
        FestivalShapes.unit(
          canvas,
          FestivalShapes.sparkle4,
          r,
          theme.accent,
          1,
        );
      case FestivalMotif.none:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _GlyphPainter old) => old.theme != theme;
}

/// Vật treo nhỏ ở 2 góc AppBar (đèn lồng Tết, đèn ông sao, quả châu Noel,
/// sao vàng). Đung đưa nhẹ 3.6s/chu kỳ. Lễ không có vật treo -> rỗng.
class FestivalOrnament extends StatefulWidget {
  final FestivalTheme? theme;

  /// Bên phải: lệch pha để 2 bên không đung đưa giống hệt nhau.
  final bool mirrored;

  const FestivalOrnament({super.key, this.theme, this.mirrored = false});

  static bool hasOrnament(FestivalTheme t) => switch (t.festival) {
    Festival.tet ||
    Festival.midAutumn ||
    Festival.christmas ||
    Festival.reunification ||
    Festival.nationalDay => true,
    _ => false,
  };

  @override
  State<FestivalOrnament> createState() => _FestivalOrnamentState();
}

class _FestivalOrnamentState extends State<FestivalOrnament>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  FestivalTheme get _theme => widget.theme ?? FestivalTheme.current;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (FestivalOrnament.hasOrnament(_theme) &&
        !MediaQuery.disableAnimationsOf(context)) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = _theme;
    if (!FestivalOrnament.hasOrnament(t)) return const SizedBox.shrink();

    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(40, 50),
          painter: _OrnamentPainter(
            t,
            _ctrl,
            widget.mirrored ? math.pi * .8 : 0,
          ),
        ),
      ),
    );
  }
}

class _OrnamentPainter extends CustomPainter {
  final FestivalTheme theme;
  final Animation<double> anim;
  final double phase;

  _OrnamentPainter(this.theme, this.anim, this.phase) : super(repaint: anim);

  @override
  void paint(Canvas canvas, Size size) {
    final angle = math.sin(anim.value * math.pi * 2 + phase) * .09;
    final pivot = Offset(size.width / 2, 0);
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(angle);

    final string = Paint()
      ..isAntiAlias = true
      ..strokeWidth = 1
      ..color = theme.accent.withValues(alpha: .7);

    switch (theme.festival) {
      case Festival.tet:
        canvas.drawLine(Offset.zero, const Offset(0, 14), string);
        canvas.translate(0, 26);
        FestivalShapes.lantern(
          canvas,
          17,
          const Color(0xFFD32F2F),
          theme.accent,
          1,
        );
      case Festival.midAutumn:
        canvas.drawLine(Offset.zero, const Offset(0, 16), string);
        canvas.translate(0, 26);
        FestivalShapes.starLantern(
          canvas,
          18,
          const Color(0xFFE53935),
          theme.accent,
          1,
        );
      case Festival.christmas:
        canvas.drawLine(Offset.zero, const Offset(0, 18), string);
        canvas.translate(0, 28);
        FestivalShapes.bauble(
          canvas,
          8,
          const Color(0xFFE0B260),
          const Color(0xFFFFF3DF),
          1,
        );
      case Festival.reunification:
      case Festival.nationalDay:
        canvas.drawLine(Offset.zero, const Offset(0, 16), string);
        canvas.translate(0, 27);
        FestivalShapes.unit(
          canvas,
          FestivalShapes.star5,
          13,
          const Color(0xFFDA251D),
          1,
        );
        FestivalShapes.unit(canvas, FestivalShapes.star5, 8, theme.accent, 1);
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _OrnamentPainter old) =>
      old.theme != theme || old.phase != phase || old.anim != anim;
}
