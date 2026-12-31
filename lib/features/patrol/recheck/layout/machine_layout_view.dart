import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:chuphinh/features/patrol/recheck/layout/machine_layout.dart';
import 'package:chuphinh/shared/animations/ambient_loop.dart';

/// Máy cần tô sáng trên layout.
class LayoutMarker {
  final LayoutMachine machine;
  final int count;
  final Color color;

  /// PIC hiện dưới mã máy ("Mr A" / "Mr A +1"); null = không hiện.
  final String? pic;

  const LayoutMarker({
    required this.machine,
    required this.count,
    required this.color,
    this.pic,
  });
}

/// Bản vẽ 1 xưởng: zoom/kéo bằng InteractiveViewer, máy cần recheck tô màu
/// theo mức rủi ro + badge số lỗi (kích thước badge cố định trên màn hình).
class MachineLayoutView extends StatefulWidget {
  final MachineLayout layout;
  final List<LayoutMarker> markers;
  final String? selectedId;
  final ValueChanged<LayoutMarker> onTapMarker;

  /// Chạm chỗ không có máy cần recheck (bỏ chọn).
  final VoidCallback? onTapEmpty;

  const MachineLayoutView({
    super.key,
    required this.layout,
    required this.markers,
    required this.onTapMarker,
    this.onTapEmpty,
    this.selectedId,
  });

  @override
  State<MachineLayoutView> createState() => MachineLayoutViewState();
}

class MachineLayoutViewState extends State<MachineLayoutView>
    with TickerProviderStateMixin, AmbientLoopStateMixin {
  final TransformationController _transform = TransformationController();

  /// Nhịp sáng của máy cần recheck (2s/chu kỳ), ~30fps theo [AmbientClock]:
  /// bản vẽ lớn + ColorFilter vẽ lại mỗi frame nên giảm nửa số frame.
  /// Tắt animation / route bị che: tự dừng.
  late final AmbientLoop _pulse = ambientLoop(const Duration(seconds: 2));

  AnimationController? _zoomAnim;
  Size _viewport = Size.zero;

  /// Bản vẽ kiểu "giấy": trắng -> #F8FAFC, đen -> xanh than #1E293B (nét
  /// đậm, tương phản cao, dịu mắt hơn trắng/đen thuần).
  static const _paperDrawing = ColorFilter.matrix([
    .8549, 0, 0, 0, 30, //
    0, .8196, 0, 0, 41, //
    0, 0, .7569, 0, 59, //
    0, 0, 0, 1, 0,
  ]);

  static const panelColor = Color(0xFFF8FAFC);

  /// Đang dùng ảnh gốc (zoom sâu) thay vì ảnh overview.
  bool _useFull = false;
  double _dpr = 1;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_syncImage);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dpr = MediaQuery.devicePixelRatioOf(context);
  }

  /// Bản vẽ hiển thị rộng hơn ảnh overview (px thật) -> đổi sang ảnh gốc;
  /// chỉ setState khi đổi trạng thái.
  void _syncImage() {
    final ov = widget.layout.overviewSize;
    if (ov == null || _viewport.isEmpty) return;
    final shownPx =
        _crop.width * _fitScale * _transform.value.getMaxScaleOnAxis() * _dpr;
    final full = shownPx > ov.width * 1.15;
    if (full != _useFull) setState(() => _useFull = full);
  }

  /// Lần build kế tiếp (đã biết kích thước khung) tự zoom vào vùng có máy.
  bool _autoFitPending = true;

  @override
  void didUpdateWidget(covariant MachineLayoutView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layout.id != widget.layout.id) {
      _autoFitPending = true;
      _useFull = false;
    }
  }

  @override
  void dispose() {
    _zoomAnim?.dispose();
    _transform
      ..removeListener(_syncImage)
      ..dispose();
    super.dispose();
  }

  Rect get _crop => widget.layout.crop;

  double get _fitScale => _viewport.isEmpty
      ? 1
      : math.min(
          _viewport.width / _crop.width,
          _viewport.height / _crop.height,
        );

  /// Toạ độ trang -> toạ độ con của InteractiveViewer (trước transform).
  Offset _pageToChild(Offset page) {
    final s = _fitScale;
    final dx = (_viewport.width - _crop.width * s) / 2;
    final dy = (_viewport.height - _crop.height * s) / 2;
    return Offset(
      dx + (page.dx - _crop.left) * s,
      dy + (page.dy - _crop.top) * s,
    );
  }

  void resetView({bool animate = true}) =>
      _animateTo(Matrix4.identity(), animate: animate);

  /// Zoom tới máy [id] (máy chiếm ~1/6 khung nhìn).
  void focusMachine(String id) {
    final m = widget.layout.machines[id];
    if (m == null) return;
    final b = m.bounds;
    final side = math.max(b.width, b.height) * 6;
    _zoomToRect(
      Rect.fromCenter(center: b.center, width: side, height: side),
      minScale: 1.5,
    );
  }

  /// Zoom vừa khít các máy cần recheck (màn dọc: bản vẽ ngang chỉ chiếm
  /// 1 dải nhỏ nếu để toàn cảnh). 1 máy: vùng quanh máy rộng ~1/3 xưởng.
  void fitMarkers({bool animate = true}) {
    if (widget.markers.isEmpty) return resetView(animate: animate);
    var r = widget.markers.first.machine.bounds;
    for (final mk in widget.markers.skip(1)) {
      r = r.expandToInclude(mk.machine.bounds);
    }
    final minSide = _crop.shortestSide / 3;
    r = Rect.fromCenter(
      center: r.center,
      width: math.max(r.width, minSide),
      height: math.max(r.height, minSide),
    ).inflate(_crop.shortestSide * .04);

    // Màn dọc + bản vẽ ngang: "contain" chỉ còn 1 dải mỏng giữa khung. Zoom
    // tối thiểu để bản vẽ cao ~80% khung (kéo ngang để xem phần còn lại).
    final drawnH = _crop.height * _fitScale;
    final cover = drawnH <= 0 ? 1.0 : _viewport.height * .8 / drawnH;
    _zoomToRect(r, animate: animate, minScale: cover.clamp(1.0, 3.0));
  }

  /// Đưa vùng [page] (toạ độ trang) vào giữa khung nhìn.
  void _zoomToRect(Rect page, {bool animate = true, double minScale = 1}) {
    if (_viewport.isEmpty) return;
    final c = _pageToChild(page.center);
    final s = _fitScale;
    final scale = math
        .min(
          _viewport.width / (page.width * s),
          _viewport.height / (page.height * s),
        )
        .clamp(minScale, 24.0);
    final target = Matrix4.identity()
      ..translateByDouble(
        _viewport.width / 2 - c.dx * scale,
        _viewport.height / 2 - c.dy * scale,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
    _animateTo(target, animate: animate);
  }

  void _animateTo(Matrix4 target, {bool animate = true}) {
    _zoomAnim?.dispose();
    _zoomAnim = null;
    if (!animate || MediaQuery.disableAnimationsOf(context)) {
      _transform.value = target;
      return;
    }
    final ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    final tween = Matrix4Tween(begin: _transform.value, end: target);
    final curve = CurvedAnimation(parent: ctrl, curve: Curves.easeInOutCubic);
    ctrl.addListener(() => _transform.value = tween.evaluate(curve));
    _zoomAnim = ctrl..forward();
  }

  void _onTapUp(TapUpDetails d) {
    // localPosition nằm trong hệ toạ độ bản vẽ (đã qua FittedBox + viewer).
    final page = d.localPosition + _crop.topLeft;
    final scale = _fitScale * _transform.value.getMaxScaleOnAxis();
    // Ngón tay: nhận chạm lệch ~22px quanh máy hoặc trúng badge số lỗi.
    final slop = 22 / scale;
    LayoutMarker? best;
    var bestDist = double.infinity;
    for (final mk in widget.markers) {
      final b = mk.machine.bounds;
      if (mk.machine.path.contains(page)) {
        best = mk;
        break;
      }
      final dist = math.min(
        (b.center - page).distance,
        (b.topRight - page).distance,
      );
      final onBadge = (b.topRight - page).distance < slop;
      if ((b.inflate(slop).contains(page) || onBadge) && dist < bestDist) {
        best = mk;
        bestDist = dist;
      }
    }
    if (best != null) {
      widget.onTapMarker(best);
    } else {
      widget.onTapEmpty?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final crop = layout.crop;
    // Ảnh > 4096px: giảm khi decode (giới hạn texture WebGL trên iOS).
    final cacheW = layout.imageSize.width > 4096 ? 4096 : null;
    final overview = _useFull ? null : layout.overview();

    return LayoutBuilder(
      builder: (context, box) {
        _viewport = box.biggest;
        if (_autoFitPending && !_viewport.isEmpty) {
          _autoFitPending = false;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) fitMarkers(animate: false);
          });
        }
        return InteractiveViewer(
          transformationController: _transform,
          minScale: 1,
          maxScale: 30,
          boundaryMargin: const EdgeInsets.all(120),
          child: SizedBox(
            width: box.maxWidth,
            height: box.maxHeight,
            child: FittedBox(
              child: SizedBox(
                width: crop.width,
                height: crop.height,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: _onTapUp,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Toàn cảnh: ảnh overview (nét giữ rõ); zoom sâu: ảnh
                      // gốc. gaplessPlayback giữ ảnh cũ tới khi ảnh mới
                      // decode xong -> không nháy trắng khi đổi.
                      ColorFiltered(
                        colorFilter: _paperDrawing,
                        child: Image(
                          image: overview ?? layout.image(cacheWidth: cacheW),
                          fit: BoxFit.fill,
                          filterQuality: FilterQuality.medium,
                          gaplessPlayback: true,
                          // Ảnh lỗi (mạng / thiếu file): vẫn hiện máy + badge.
                          errorBuilder: (_, __, ___) => const Center(
                            child: Text(
                              'Không tải được bản vẽ',
                              style: TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 24,
                              ),
                            ),
                          ),
                        ),
                      ),
                      RepaintBoundary(
                        child: CustomPaint(painter: _OutlinePainter(layout)),
                      ),
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: _LayoutPainter(
                            layout: layout,
                            markers: widget.markers,
                            selectedId: widget.selectedId,
                            transform: _transform,
                            pulse: _pulse,
                            fitScale: () => _fitScale,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Viền mảnh mọi máy (hairline = 1px ở mọi mức zoom), vẽ 1 lần.
class _OutlinePainter extends CustomPainter {
  final MachineLayout layout;

  _OutlinePainter(this.layout);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0
      ..color = const Color(0xFF3B82F6).withValues(alpha: .35);
    canvas.translate(-layout.crop.left, -layout.crop.top);
    for (final m in layout.machines.values) {
      canvas.drawPath(m.path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _OutlinePainter old) => old.layout != layout;
}

class _LayoutPainter extends CustomPainter {
  final MachineLayout layout;
  final List<LayoutMarker> markers;
  final String? selectedId;
  final TransformationController transform;
  final Animation<double> pulse;
  final double Function() fitScale;

  _LayoutPainter({
    required this.layout,
    required this.markers,
    required this.selectedId,
    required this.transform,
    required this.pulse,
    required this.fitScale,
  }) : super(repaint: Listenable.merge([transform, pulse]));

  @override
  void paint(Canvas canvas, Size size) {
    final crop = layout.crop;
    // Số px màn hình cho 1 đơn vị bản vẽ.
    final scale = fitScale() * transform.value.getMaxScaleOnAxis();
    final px = 1 / scale;

    canvas.save();
    canvas.translate(-crop.left, -crop.top);

    final t = pulse.value;
    for (final mk in markers) {
      final m = mk.machine;
      final selected = m.id == selectedId;
      final glow = .5 + .5 * math.sin(t * math.pi * 2);

      // Quầng sáng (bán kính tối thiểu ~14px để thấy được khi thu nhỏ).
      final r =
          math.max(m.bounds.longestSide * .75, 14 * px) * (1 + .25 * glow);
      canvas.drawCircle(
        m.bounds.center,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              mk.color.withValues(alpha: .45 * (.6 + .4 * glow)),
              mk.color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: m.bounds.center, radius: r)),
      );

      canvas.drawPath(
        m.path,
        Paint()..color = mk.color.withValues(alpha: selected ? .75 : .5),
      );
      canvas.drawPath(
        m.path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (selected ? 2.5 : 1.5) * px
          ..color = selected ? Colors.white : mk.color,
      );
    }

    // Nhãn + badge vẽ sau cùng để không bị máy khác đè.
    _paintLabels(canvas, px);
    for (final mk in markers) {
      _paintBadge(canvas, mk, px);
    }
    canvas.restore();
  }

  /// Nhãn mã máy + PIC dưới mỗi máy, cỡ chữ cố định trên màn hình. Nhãn đè
  /// lên nhãn / badge đã có thì bỏ qua (zoom vào sẽ hiện). Máy đang chọn luôn
  /// có nhãn, sau đó theo thứ tự [markers] (rủi ro cao trước).
  void _paintLabels(Canvas canvas, double px) {
    final taken = [
      for (final mk in markers)
        Rect.fromCircle(center: mk.machine.bounds.topRight, radius: 10.5 * px),
    ];
    final ordered = [
      for (final mk in markers)
        if (mk.machine.id == selectedId) mk,
      for (final mk in markers)
        if (mk.machine.id != selectedId) mk,
    ];
    for (final mk in ordered) {
      final b = mk.machine.bounds;
      final tp = TextPainter(
        text: TextSpan(
          text: mk.machine.id,
          style: TextStyle(
            fontSize: 11 * px,
            color: Colors.white,
            fontWeight: FontWeight.w700,
            height: 1.15,
          ),
          children: [
            if (mk.pic != null)
              TextSpan(
                text: '\n${mk.pic}',
                style: const TextStyle(
                  color: Color(0xFF7DD3FC),
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      final topLeft = Offset(b.center.dx - tp.width / 2, b.bottom + 5 * px);
      final box = (topLeft & tp.size).inflate(3 * px);
      if (mk.machine.id == selectedId || !taken.any(box.overlaps)) {
        taken.add(box);
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, Radius.circular(4 * px)),
          Paint()..color = const Color(0xD9111827),
        );
        tp.paint(canvas, topLeft);
      }
      tp.dispose();
    }
  }

  void _paintBadge(Canvas canvas, LayoutMarker mk, double px) {
    final b = mk.machine.bounds;
    final anchor = Offset(b.right, b.top);
    final r = 9 * px;

    // Bóng mờ để badge nổi trên nền giấy sáng.
    canvas.drawCircle(
      anchor,
      r + px * 3,
      Paint()..color = Colors.black.withValues(alpha: .22),
    );
    canvas.drawCircle(anchor, r + px * 1.5, Paint()..color = Colors.white);
    canvas.drawCircle(anchor, r, Paint()..color = mk.color);
    _text(
      canvas,
      '${mk.count}',
      anchor,
      10 * px,
      Colors.white,
      FontWeight.w800,
    );
  }

  void _text(
    Canvas canvas,
    String text,
    Offset center,
    double fontSize,
    Color color,
    FontWeight weight,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          color: color,
          fontWeight: weight,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _LayoutPainter old) =>
      old.layout != layout ||
      old.markers != markers ||
      old.selectedId != selectedId;
}
