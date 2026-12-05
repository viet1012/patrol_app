import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Hình vẽ dùng chung cho hoạ tiết lễ hội. Path dựng 1 lần theo đơn vị
/// (bán kính 1, tâm gốc toạ độ); khi vẽ chỉ translate/rotate/scale.
abstract final class FestivalShapes {
  /// Cánh hoa giọt nước, cao 2 (y từ -1 đến 1).
  static final Path petal = Path()
    ..moveTo(0, -1)
    ..quadraticBezierTo(.78, -.25, 0, 1)
    ..quadraticBezierTo(-.78, -.25, 0, -1)
    ..close();

  /// Hoa 5 cánh (mai / đào), bán kính 1.
  static final Path flower = () {
    final one = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(0, -.5), width: .66, height: 1.0),
      );
    final path = Path();
    for (var i = 0; i < 5; i++) {
      path.addPath(
        one.transform(Matrix4.rotationZ(i * 2 * math.pi / 5).storage),
        Offset.zero,
      );
    }
    return path;
  }();

  static final Path star5 = _star(5, 1, .42);
  static final Path sparkle4 = _star(4, 1, .2);

  static Path _star(int points, double outer, double inner) {
    final path = Path();
    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? outer : inner;
      final a = -math.pi / 2 + i * math.pi / points;
      final p = Offset(math.cos(a) * r, math.sin(a) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  static final Paint _fill = Paint()..isAntiAlias = true;
  static final Paint _stroke = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Hoa mai/đào: [radius] px, tâm tại gốc toạ độ hiện tại.
  static void blossom(
    Canvas c,
    double radius,
    Color petalColor,
    Color core,
    double alpha,
  ) {
    c.save();
    c.scale(radius);
    _fill.color = petalColor.withValues(alpha: alpha);
    c.drawPath(flower, _fill);
    _fill.color = Colors.white.withValues(alpha: .22 * alpha);
    c.drawCircle(const Offset(0, -.42), .16, _fill);
    _fill.color = core.withValues(alpha: alpha);
    c.drawCircle(Offset.zero, .24, _fill);
    c.restore();
  }

  /// Đèn lồng tròn: rộng [s] px, tâm tại gốc toạ độ.
  static void lantern(
    Canvas c,
    double s,
    Color body,
    Color gold,
    double alpha,
  ) {
    final h = s * 1.2;
    _fill.color = body.withValues(alpha: .10 * alpha);
    c.drawCircle(Offset.zero, s * 1.3, _fill);
    _fill.color = gold.withValues(alpha: .10 * alpha);
    c.drawCircle(Offset.zero, s * .85, _fill);

    _fill.color = body.withValues(alpha: alpha);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: s, height: h),
      _fill,
    );
    _fill.color = const Color(0xFFFFE6A0).withValues(alpha: .38 * alpha);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: s * .42, height: h * .78),
      _fill,
    );

    _stroke
      ..strokeWidth = math.max(.6, s * .04)
      ..color = Colors.black.withValues(alpha: .2 * alpha);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: s * .7, height: h),
      _stroke,
    );

    _fill.color = gold.withValues(alpha: alpha);
    final cap = Radius.circular(s * .05);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -h / 2),
          width: s * .5,
          height: h * .12,
        ),
        cap,
      ),
      _fill,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, h / 2),
          width: s * .5,
          height: h * .12,
        ),
        cap,
      ),
      _fill,
    );

    _stroke
      ..strokeWidth = math.max(.7, s * .045)
      ..color = gold.withValues(alpha: .9 * alpha);
    final top = h / 2 + h * .06;
    c.drawLine(Offset(0, top), Offset(0, top + h * .34), _stroke);
    c.drawLine(
      Offset(0, top + h * .18),
      Offset(-s * .09, top + h * .34),
      _stroke,
    );
    c.drawLine(
      Offset(0, top + h * .18),
      Offset(s * .09, top + h * .34),
      _stroke,
    );
  }

  /// Đèn ông sao: bán kính [s] * .6 px, tâm tại gốc toạ độ.
  static void starLantern(
    Canvas c,
    double s,
    Color body,
    Color gold,
    double alpha,
  ) {
    final r = s * .6;
    _fill.color = body.withValues(alpha: .12 * alpha);
    c.drawCircle(Offset.zero, s * 1.25, _fill);
    _fill.color = gold.withValues(alpha: .10 * alpha);
    c.drawCircle(Offset.zero, s * .8, _fill);

    // Đuôi tua giấy.
    _stroke
      ..strokeWidth = math.max(.7, s * .05)
      ..color = gold.withValues(alpha: .75 * alpha);
    c.drawLine(Offset(-r * .55, r * .75), Offset(-r * .75, r * 1.6), _stroke);
    c.drawLine(Offset(r * .55, r * .75), Offset(r * .75, r * 1.6), _stroke);

    c.save();
    c.scale(r);
    _fill.color = body.withValues(alpha: alpha);
    c.drawPath(star5, _fill);
    _stroke
      ..strokeWidth = 1.1 / r
      ..color = gold.withValues(alpha: alpha);
    c.drawPath(star5, _stroke);
    c.scale(.42);
    _fill.color = const Color(0xFFFFE6A0).withValues(alpha: .6 * alpha);
    c.drawPath(star5, _fill);
    c.restore();
  }

  /// Quả châu Noel: bán kính [r] px.
  static void bauble(Canvas c, double r, Color body, Color gold, double alpha) {
    _fill.color = body.withValues(alpha: .14 * alpha);
    c.drawCircle(Offset.zero, r * 1.7, _fill);
    _fill.color = body.withValues(alpha: alpha);
    c.drawCircle(Offset.zero, r, _fill);
    _fill.color = Colors.white.withValues(alpha: .45 * alpha);
    c.drawCircle(Offset(-r * .35, -r * .35), r * .22, _fill);
    _stroke
      ..strokeWidth = math.max(.6, r * .08)
      ..color = gold.withValues(alpha: .7 * alpha);
    c.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: r * .72),
      .3,
      2.4,
      false,
      _stroke,
    );
    _fill.color = gold.withValues(alpha: alpha);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -r * 1.05),
          width: r * .55,
          height: r * .32,
        ),
        Radius.circular(r * .08),
      ),
      _fill,
    );
  }

  /// Bông tuyết 6 nhánh: bán kính [r] px.
  static void snowflake(Canvas c, double r, Color color, double alpha) {
    _stroke
      ..strokeWidth = math.max(.6, r * .14)
      ..color = color.withValues(alpha: alpha);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final dir = Offset(math.cos(a), math.sin(a));
      c.drawLine(Offset.zero, dir * r, _stroke);
      final mid = dir * (r * .55);
      final n1 = Offset(math.cos(a + .6), math.sin(a + .6)) * (r * .3);
      final n2 = Offset(math.cos(a - .6), math.sin(a - .6)) * (r * .3);
      c.drawLine(mid, mid + n1, _stroke);
      c.drawLine(mid, mid + n2, _stroke);
    }
  }

  /// Vẽ [path] đơn vị với bán kính [r] px.
  static void unit(Canvas c, Path path, double r, Color color, double alpha) {
    c.save();
    c.scale(r);
    _fill.color = color.withValues(alpha: alpha);
    c.drawPath(path, _fill);
    c.restore();
  }
}
