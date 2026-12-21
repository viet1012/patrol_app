import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:chuphinh/core/api/api_config.dart';
import 'package:chuphinh/shared/widgets/common_ui_helper.dart';
import 'package:chuphinh/core/models/patrol_report_model.dart';

class _PatrolDialogTheme {
  static const Color primary = Color(0xFF93E4FF);
  static const Color text = Color(0xFFF8FAFC);
  static const Color subText = Color(0xFFA9B8CA);

  static const Color border = Color(0x5C9CC8E7);
  static const Color borderSoft = Color(0x3D9CC8E7);

  static const LinearGradient dialogGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xE6122034), Color(0xE80C1828), Color(0xE5162940)],
  );

  static const LinearGradient glassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x2EFFFFFF), Color(0x14FFFFFF), Color(0x0A8ECDF5)],
  );

  static const LinearGradient imageGlassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x382A405C), Color(0x20172A42), Color(0x301D3651)],
  );

  static BoxShadow get shadow => BoxShadow(
    color: Colors.black.withValues(alpha: .34),
    blurRadius: 30,
    offset: const Offset(0, 18),
  );

  static BoxShadow get glassShadow => BoxShadow(
    color: Colors.black.withValues(alpha: .18),
    blurRadius: 18,
    offset: const Offset(0, 9),
  );
}

class PatrolImagesDialog {
  static void show({
    required BuildContext context,
    required String title,
    required PatrolReportModel e,
    required List<String> names,
    String emptyText = 'No images',
  }) {
    if (names.isEmpty) {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(content: Text(emptyText)),
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: .72),
      builder: (_) => _PatrolImagesDialogView(
        title: title,
        e: e,
        names: names,
        baseUrl: ApiConfig.baseUrl,
      ),
    );
  }
}

class _PatrolImagesDialogView extends StatelessWidget {
  final String title;
  final PatrolReportModel e;
  final List<String> names;
  final String baseUrl;

  const _PatrolImagesDialogView({
    required this.title,
    required this.e,
    required this.names,
    required this.baseUrl,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    final cols = size.width >= 1400
        ? 3
        : size.width >= 980
        ? 2
        : 1;

    return Dialog(
      insetPadding: const EdgeInsets.all(4),
      backgroundColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            width: size.width * 0.985,
            height: size.height * 0.985,
            decoration: BoxDecoration(
              gradient: _PatrolDialogTheme.dialogGradient,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: .14)),
              boxShadow: [_PatrolDialogTheme.shadow],
            ),
            child: Column(
              children: [
                // ===== Top bar =====
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    gradient: _PatrolDialogTheme.glassGradient,
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.white.withValues(alpha: .07),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: _PatrolDialogTheme.primary.withValues(
                            alpha: .10,
                          ),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: _PatrolDialogTheme.primary.withValues(
                              alpha: .24,
                            ),
                          ),
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          color: _PatrolDialogTheme.primary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                color: _PatrolDialogTheme.text,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: .2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              '${names.length} images',
                              style: const TextStyle(
                                color: _PatrolDialogTheme.subText,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: .045),
                          foregroundColor: Colors.white70,
                        ),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),

                // ===== Images area (ít ?nh thì phóng to l?p full) =====
                Expanded(
                  flex: 6,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
                    child: (names.length <= cols)
                        ? Row(
                            children: [
                              for (int i = 0; i < names.length; i++) ...[
                                Expanded(
                                  child: _ImageTile(
                                    names: names,
                                    baseUrl: baseUrl,
                                    e: e,
                                    title: title,
                                    index: i,
                                  ),
                                ),
                                if (i != names.length - 1)
                                  const SizedBox(width: 4),
                              ],
                            ],
                          )
                        : GridView.builder(
                            shrinkWrap: false,
                            primary: false,
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: names.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: cols,
                                  crossAxisSpacing: 4,
                                  mainAxisSpacing: 4,
                                  childAspectRatio: cols == 1 ? 16 / 10 : 4 / 3,
                                ),
                            itemBuilder: (_, i) => _ImageTile(
                              names: names,
                              baseUrl: baseUrl,
                              e: e,
                              title: title,
                              index: i,
                            ),
                          ),
                  ),
                ),

                // ===== Info panel =====
                Expanded(
                  flex: 3,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            gradient: _PatrolDialogTheme.glassGradient,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _PatrolDialogTheme.border,
                            ),
                            boxShadow: [_PatrolDialogTheme.glassShadow],
                          ),
                          child: LayoutBuilder(
                            builder: (context, c) {
                              final isWide = c.maxWidth >= 900;

                              if (!isWide) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _InfoRow2('QR Code', e.qr_key ?? '-'),
                                    _InfoRow2('Group', e.grp),
                                    _InfoRow2('Plant', e.plant),
                                    _InfoRow2('Division', e.division),
                                    _InfoRow2('Area', e.area),
                                    _InfoRow2('Machine', e.machine),
                                    _InfoRow2(
                                      'Machine Name',
                                      e.machineName ?? '-',
                                    ),
                                    _InfoRow2('PIC', e.pic ?? '-'),
                                    Divider(
                                      height: 10,
                                      color: Colors.white.withValues(
                                        alpha: .07,
                                      ),
                                    ),
                                    _InfoRow2(
                                      'Created',
                                      CommonUI.fmtDate(e.createdAt),
                                    ),
                                    _InfoRow2(
                                      'Due',
                                      CommonUI.fmtDate(e.dueDate),
                                    ),
                                    _InfoRow2('Check Info', e.checkInfo),
                                    _InfoRow2('Risk F', e.riskFreq),
                                    _InfoRow2('Risk P', e.riskProb),
                                    _InfoRow2('Risk S', e.riskSev),
                                    Divider(
                                      height: 10,
                                      color: Colors.white.withValues(
                                        alpha: .07,
                                      ),
                                    ),
                                    _RiskTotalCard(e.riskTotal),
                                    Divider(
                                      height: 10,
                                      color: Colors.white.withValues(
                                        alpha: .07,
                                      ),
                                    ),
                                    _InfoBlock('Comment', e.comment),
                                    const SizedBox(height: 4),
                                    _InfoBlock(
                                      'Countermeasure',
                                      e.countermeasure,
                                    ),
                                  ],
                                );
                              }

                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: Column(
                                      children: [
                                        _InfoRow2('QR Code', e.qr_key ?? '-'),
                                        _InfoRow2('Group', e.grp),
                                        _InfoRow2('Plant', e.plant),
                                        _InfoRow2('Division', e.division),
                                        _InfoRow2('Area', e.area),
                                        _InfoRow2('Machine', e.machine),
                                        _InfoRow2(
                                          'Machine Name',
                                          e.machineName ?? '-',
                                        ),
                                        _InfoRow2('PIC', e.pic ?? '-'),
                                        _InfoRow2(
                                          'Due',
                                          CommonUI.fmtDate(e.dueDate),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    flex: 5,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _InfoBlock('Comment', e.comment),
                                        const SizedBox(height: 4),
                                        _InfoBlock(
                                          'Countermeasure',
                                          e.countermeasure,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    flex: 1,
                                    child: _RiskTotalCard(e.riskTotal),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImageTile extends StatelessWidget {
  final List<String> names;
  final String baseUrl;
  final PatrolReportModel e;
  final String title;
  final int index;

  const _ImageTile({
    required this.names,
    required this.baseUrl,
    required this.e,
    required this.title,
    required this.index,
  });

  int get total => names.length;

  @override
  Widget build(BuildContext context) {
    final urls = [for (final n in names) '$baseUrl/images/$n'];
    final url = urls[index];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => FullImageDialog.show(
          context: context,
          imageUrls: urls,
          e: e,
          title: title,
          index: index,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: Colors.transparent,
            border: Border.all(color: Colors.white.withValues(alpha: .12)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  url,
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                  // Ảnh gốc ~1920px thu về vài trăm px: medium (mipmap) mịn
                  // và nét hơn high (cubic không mipmap -> răng cưa).
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                ),

                Positioned(
                  left: 6,
                  top: 6,
                  child: _ImageIndexBadge(index: index, total: total),
                ),

                const Positioned(right: 6, top: 6, child: _ImageExpandBadge()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImageIndexBadge extends StatelessWidget {
  final int index;
  final int total;

  const _ImageIndexBadge({required this.index, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xB31A2A40),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: .18)),
      ),
      child: Text(
        '${index + 1}/$total',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ImageExpandBadge extends StatelessWidget {
  const _ImageExpandBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: const Color(0xB31A2A40),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.white.withValues(alpha: .18)),
      ),
      child: const Icon(
        Icons.open_in_full_rounded,
        size: 15,
        color: Colors.white,
      ),
    );
  }
}

class FullImageDialog {
  static void show({
    required BuildContext context,
    required List<String> imageUrls,
    required PatrolReportModel e,
    required String title,
    required int index,
  }) {
    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: .86),
      builder: (_) => _FullImageView(
        imageUrls: imageUrls,
        e: e,
        title: title,
        initialIndex: index,
      ),
    );
  }
}

class _FullImageView extends StatefulWidget {
  final List<String> imageUrls;
  final PatrolReportModel e;
  final String title;
  final int initialIndex;

  const _FullImageView({
    required this.imageUrls,
    required this.e,
    required this.title,
    required this.initialIndex,
  });

  @override
  State<_FullImageView> createState() => _FullImageViewState();
}

class _FullImageViewState extends State<_FullImageView> {
  late int _index = widget.initialIndex.clamp(0, widget.imageUrls.length - 1);
  final _viewerKey = GlobalKey<_ZoomableNetworkImageState>();

  int get _total => widget.imageUrls.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheNeighbours();
  }

  /// Tải trước ảnh kề để bấm ←/→ hiện ngay.
  void _precacheNeighbours() {
    for (final i in [_index - 1, _index + 1]) {
      if (i >= 0 && i < _total) {
        precacheImage(NetworkImage(widget.imageUrls[i]), context);
      }
    }
  }

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= _total) return;
    setState(() => _index = next);
    _precacheNeighbours();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent ev) {
    if (ev is! KeyDownEvent && ev is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final k = ev.logicalKey;
    final viewer = _viewerKey.currentState;

    if (k == LogicalKeyboardKey.arrowLeft) {
      _go(-1);
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _go(1);
    } else if (k == LogicalKeyboardKey.equal ||
        k == LogicalKeyboardKey.add ||
        k == LogicalKeyboardKey.numpadAdd) {
      viewer?.zoomBy(_ZoomableNetworkImageState.stepFactor);
    } else if (k == LogicalKeyboardKey.minus ||
        k == LogicalKeyboardKey.numpadSubtract) {
      viewer?.zoomBy(1 / _ZoomableNetworkImageState.stepFactor);
    } else if (k == LogicalKeyboardKey.digit0 ||
        k == LogicalKeyboardKey.numpad0) {
      viewer?.reset();
    } else if (k == LogicalKeyboardKey.digit1 ||
        k == LogicalKeyboardKey.numpad1) {
      viewer?.zoomNative();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final e = widget.e;

    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Dialog(
        insetPadding: const EdgeInsets.all(4),
        backgroundColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        // Không BackdropFilter ở đây: nền gần như đục sẵn, còn blur toàn màn
        // hình phải tính lại mỗi frame khi zoom/pan -> giật trên web.
        child: Container(
          decoration: BoxDecoration(
            gradient: _PatrolDialogTheme.dialogGradient,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: .14)),
            boxShadow: [_PatrolDialogTheme.shadow],
          ),
          width: size.width * 0.992,
          height: size.height * 0.985,
          child: Column(
            children: [
              // ===== Top bar =====
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .025),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.white.withValues(alpha: .07),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.image_outlined,
                      color: _PatrolDialogTheme.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '${widget.title} • Image ${_index + 1}/$_total',
                        style: const TextStyle(
                          color: _PatrolDialogTheme.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: .045),
                        foregroundColor: Colors.white70,
                      ),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),

              // ===== Body =====
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final isWide = c.maxWidth >= 1100;

                    final imageView = Container(
                      margin: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        gradient: _PatrolDialogTheme.imageGlassGradient,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .16),
                        ),
                        boxShadow: [_PatrolDialogTheme.glassShadow],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: _ZoomableNetworkImage(
                                key: _viewerKey,
                                url: widget.imageUrls[_index],
                              ),
                            ),
                            if (_total > 1) ...[
                              Positioned(
                                left: 8,
                                top: 0,
                                bottom: 0,
                                child: Center(
                                  child: _NavButton(
                                    icon: Icons.chevron_left_rounded,
                                    tooltip: 'Previous (←)',
                                    onPressed: _index > 0
                                        ? () => _go(-1)
                                        : null,
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 8,
                                top: 0,
                                bottom: 0,
                                child: Center(
                                  child: _NavButton(
                                    icon: Icons.chevron_right_rounded,
                                    tooltip: 'Next (→)',
                                    onPressed: _index < _total - 1
                                        ? () => _go(1)
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );

                    final leftInfo = _InfoPanelLeft(e: e);
                    final rightInfo = _InfoPanelRight(e: e);

                    if (!isWide) {
                      return Column(
                        children: [
                          Expanded(flex: 6, child: imageView),
                          Divider(
                            height: 1,
                            color: Colors.white.withValues(alpha: .07),
                          ),
                          Expanded(
                            flex: 4,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(3),
                              child: Column(
                                children: [
                                  leftInfo,
                                  const SizedBox(height: 4),
                                  rightInfo,
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        SizedBox(
                          width: 285,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(3),
                            child: leftInfo,
                          ),
                        ),
                        VerticalDivider(
                          width: 1,
                          color: Colors.white.withValues(alpha: .07),
                        ),
                        Expanded(child: imageView),
                        VerticalDivider(
                          width: 1,
                          color: Colors.white.withValues(alpha: .07),
                        ),
                        SizedBox(
                          width: 340,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(3),
                            child: rightInfo,
                          ),
                        ),
                      ],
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

class _NavButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const _NavButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      iconSize: 30,
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xB30F1B2B),
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0x400F1B2B),
        disabledForegroundColor: Colors.white24,
        side: BorderSide(color: Colors.white.withValues(alpha: .16)),
      ),
      icon: Icon(icon),
    );
  }
}

/// Xem ảnh có zoom:
/// - Lăn chuột / pinch / kéo để zoom-pan; double-click (double-tap) zoom vào
///   đúng điểm bấm, bấm lại để về vừa khung.
/// - Thanh công cụ: −, %, +, Fit, 1:1 (1 px ảnh = 1 px màn hình) + độ phân
///   giải gốc. Phím: + − 0 1.
/// - Đổi FilterQuality theo mức zoom để không nhoè: thu nhỏ = medium
///   (mipmap); phóng vừa = high (cubic); phóng sâu (≥ [_pixelatedFrom] px màn
///   hình / px ảnh) = none -> thấy rõ từng pixel thay vì một mảng mờ.
class _ZoomableNetworkImage extends StatefulWidget {
  final String url;

  const _ZoomableNetworkImage({super.key, required this.url});

  @override
  State<_ZoomableNetworkImage> createState() => _ZoomableNetworkImageState();
}

class _ZoomableNetworkImageState extends State<_ZoomableNetworkImage>
    with SingleTickerProviderStateMixin {
  static const double stepFactor = 1.5;

  /// Zoom tối đa: 1 px ảnh = bấy nhiêu px màn hình.
  static const double _maxScreenPxPerImagePx = 8;

  /// Từ mức này trở lên vẽ nearest-neighbor (nét từng pixel).
  static const double _pixelatedFrom = 4;

  final _tc = TransformationController();
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(_onAnimTick);
  Animation<Matrix4>? _animation;

  ImageStream? _stream;
  ImageStreamListener? _listener;
  Size? _imageSize;

  Size _viewport = Size.zero;
  Size _fitted = Size.zero;
  double _dpr = 1;
  Offset? _tapPos;
  FilterQuality _quality = FilterQuality.medium;

  double get _scale => _tc.value.getMaxScaleOnAxis();

  /// Scale tại đó 1 px ảnh = 1 px thiết bị.
  double get _nativeScale {
    final img = _imageSize;
    if (img == null || _fitted.width <= 0) return 1;
    return img.width / (_fitted.width * _dpr);
  }

  double get _maxScale =>
      math.max(4.0, _nativeScale * _maxScreenPxPerImagePx).clamp(4.0, 80.0);

  @override
  void initState() {
    super.initState();
    _tc.addListener(_onTransform);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dpr = MediaQuery.devicePixelRatioOf(context);
    _resolve();
  }

  @override
  void didUpdateWidget(covariant _ZoomableNetworkImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _anim.stop();
      _tc.value = Matrix4.identity();
      _imageSize = null;
      _resolve();
    }
  }

  @override
  void dispose() {
    _unlisten();
    _anim.dispose();
    _tc.dispose();
    super.dispose();
  }

  /// Lấy kích thước thật của ảnh (cùng provider với Image bên dưới -> cache
  /// chung, không tải 2 lần).
  void _resolve() {
    final stream = NetworkImage(
      widget.url,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _unlisten();
    _listener = ImageStreamListener((info, _) {
      final size = Size(
        info.image.width.toDouble(),
        info.image.height.toDouble(),
      );
      info.dispose();
      if (mounted && size != _imageSize) setState(() => _imageSize = size);
    }, onError: (_, __) {});
    _stream = stream..addListener(_listener!);
  }

  void _unlisten() {
    final l = _listener;
    if (l != null) _stream?.removeListener(l);
    _listener = null;
    _stream = null;
  }

  FilterQuality _qualityFor(double scale) {
    final screenPxPerImagePx = scale / _nativeScale;
    if (screenPxPerImagePx < 1) return FilterQuality.medium;
    if (screenPxPerImagePx < _pixelatedFrom) return FilterQuality.high;
    return FilterQuality.none;
  }

  void _onTransform() {
    // Chỉ rebuild ảnh khi đổi mức lọc, không phải mỗi frame zoom.
    if (_qualityFor(_scale) != _quality) setState(() {});
  }

  void _onAnimTick() {
    final a = _animation;
    if (a != null) _tc.value = a.value;
  }

  /// Ma trận zoom [scale] mà điểm [focal] (toạ độ khung) đứng yên, kẹp trong
  /// biên khung như InteractiveViewer.
  Matrix4 _matrixFor(double scale, Offset focal) {
    final s = scale.clamp(1.0, _maxScale);
    final scene = _tc.toScene(focal);
    final tx = (focal.dx - scene.dx * s)
        .clamp(_viewport.width * (1 - s), 0.0)
        .toDouble();
    final ty = (focal.dy - scene.dy * s)
        .clamp(_viewport.height * (1 - s), 0.0)
        .toDouble();
    return Matrix4.diagonal3Values(s, s, 1)..setTranslationRaw(tx, ty, 0);
  }

  void _animateTo(Matrix4 target) {
    _animation = Matrix4Tween(
      begin: _tc.value,
      end: target,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward(from: 0);
  }

  Offset get _center => _viewport.center(Offset.zero);

  void zoomBy(double factor) =>
      _animateTo(_matrixFor(_scale * factor, _center));

  void reset() => _animateTo(Matrix4.identity());

  void zoomNative() {
    if (_imageSize == null) return;
    _animateTo(_matrixFor(_nativeScale, _center));
  }

  void _onDoubleTap() {
    if (_scale > 1.05) {
      reset();
      return;
    }
    // Vào thẳng 1:1 (tối thiểu 2.5x) tại điểm bấm.
    _animateTo(_matrixFor(math.max(_nativeScale, 2.5), _tapPos ?? _center));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        _viewport = c.biggest;
        final img = _imageSize;
        _fitted = img == null
            ? Size.zero
            : applyBoxFit(BoxFit.contain, img, _viewport).destination;
        _quality = _qualityFor(_scale);

        final image = Image(
          image: NetworkImage(widget.url),
          fit: BoxFit.contain,
          filterQuality: _quality,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => Center(
            child: Text(
              'Cannot load image\n${widget.url}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
          ),
          loadingBuilder: (_, w, p) =>
              p == null ? w : const Center(child: CircularProgressIndicator()),
        );

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onDoubleTapDown: (d) => _tapPos = d.localPosition,
                onDoubleTap: _onDoubleTap,
                child: InteractiveViewer(
                  transformationController: _tc,
                  minScale: 1,
                  maxScale: _maxScale,
                  onInteractionStart: (_) => _anim.stop(),
                  child: SizedBox.expand(child: image),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: Center(child: _toolbar()),
            ),
          ],
        );
      },
    );
  }

  Widget _toolbar() {
    return ValueListenableBuilder<Matrix4>(
      valueListenable: _tc,
      builder: (context, m, _) {
        final s = m.getMaxScaleOnAxis();
        final img = _imageSize;
        final atNative = img != null && (s - _nativeScale).abs() < 0.01;
        // Chỉ hiện khi đang zoom; ở mức vừa khung thì ẩn để không che ảnh.
        final zoomed = s > 1.001;

        return IgnorePointer(
          ignoring: !zoomed,
          child: AnimatedOpacity(
            opacity: zoomed ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            child: _toolbarBody(s, img, atNative),
          ),
        );
      },
    );
  }

  Widget _toolbarBody(double s, Size? img, bool atNative) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xD90F1B2B),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: .16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toolBtn(
            Icons.remove_rounded,
            'Zoom out (−)',
            s > 1.001 ? () => zoomBy(1 / stepFactor) : null,
          ),
          SizedBox(
            width: 58,
            child: Text(
              '${(s * 100).round()}%',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _toolBtn(
            Icons.add_rounded,
            'Zoom in (+)',
            s < _maxScale - 0.001 ? () => zoomBy(stepFactor) : null,
          ),
          Container(
            width: 1,
            height: 20,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: Colors.white24,
          ),
          _toolBtn(
            Icons.fit_screen_rounded,
            'Fit (0)',
            s > 1.001 ? reset : null,
          ),
          Tooltip(
            message: 'Actual pixels (1)',
            child: TextButton(
              onPressed: img == null || atNative ? null : zoomNative,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white38,
                minimumSize: const Size(40, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text(
                '1:1',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          if (img != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 10),
              child: Text(
                '${img.width.round()}×${img.height.round()}',
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _toolBtn(IconData icon, String tooltip, VoidCallback? onPressed) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      color: Colors.white,
      disabledColor: Colors.white30,
      visualDensity: VisualDensity.compact,
    );
  }
}

/// ===== Left panel: info nhanh =====
class _InfoPanelLeft extends StatelessWidget {
  final PatrolReportModel e;

  const _InfoPanelLeft({required this.e});

  @override
  Widget build(BuildContext context) {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoRow2('QR Code', e.qr_key ?? '-'),
          _InfoRow2('Group', e.grp),
          _InfoRow2('Plant', e.plant),
          _InfoRow2('Division', e.division),
          _InfoRow2('Area', e.area),
          _InfoRow2('Machine', e.machine),
          _InfoRow2('Machine Name', e.machineName ?? '-'),
          _InfoRow2('Patrol User', e.patrol_user ?? '-'),
          _InfoRow2('PIC', e.pic ?? '-'),
          Divider(height: 10, color: Colors.white.withValues(alpha: .07)),
          _InfoRow2('Created', CommonUI.fmtDate(e.createdAt)),
          _InfoRow2('Due', CommonUI.fmtDate(e.dueDate)),
          _InfoRow2('Check Info', e.checkInfo),
          Divider(height: 10, color: Colors.white.withValues(alpha: .07)),
          _InfoRow2('Risk F', e.riskFreq),
          _InfoRow2('Risk P', e.riskProb),
          _InfoRow2('Risk S', e.riskSev),
        ],
      ),
    );
  }
}

/// ===== Right panel: risk + comment =====
class _InfoPanelRight extends StatelessWidget {
  final PatrolReportModel e;

  const _InfoPanelRight({required this.e});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _panel(child: _RiskTotalCard(e.riskTotal)),
        const SizedBox(height: 8),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoBlock('Comment', e.comment),
              const SizedBox(height: 4),
              _InfoBlock('Countermeasure', e.countermeasure),
            ],
          ),
        ),
      ],
    );
  }
}

Widget _panel({required Widget child}) {
  return ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          gradient: _PatrolDialogTheme.glassGradient,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _PatrolDialogTheme.borderSoft),
          boxShadow: [_PatrolDialogTheme.glassShadow],
        ),
        child: child,
      ),
    ),
  );
}

class _RiskTotalCard extends StatelessWidget {
  final String risk;

  const _RiskTotalCard(this.risk);

  @override
  Widget build(BuildContext context) {
    final r = risk.trim().toUpperCase();

    final Color mainColor = CommonUI.riskColor(r);

    final Color border = mainColor.withValues(alpha: .72);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            mainColor.withValues(alpha: .16),
            const Color(0x44243B56),
            const Color(0x26172A42),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: mainColor.withValues(alpha: .18),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'RISK LEVEL',
            style: TextStyle(
              color: mainColor,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            r.isEmpty ? '-' : r,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: mainColor,
              fontSize: 35,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow2 extends StatelessWidget {
  final String k;
  final String v;

  const _InfoRow2(this.k, this.v);

  @override
  Widget build(BuildContext context) {
    final value = v.trim().isEmpty ? '-' : v.trim();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: .06)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              k.toUpperCase(),
              style: TextStyle(
                fontSize: 16,
                color: _PatrolDialogTheme.subText,
                fontWeight: FontWeight.w800,
                letterSpacing: .35,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _PatrolDialogTheme.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBlock extends StatelessWidget {
  final String k;
  final String v;

  const _InfoBlock(this.k, this.v);

  @override
  Widget build(BuildContext context) {
    final value = v.trim().isEmpty ? '-' : v.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          k,
          style: const TextStyle(
            fontSize: 18,
            color: _PatrolDialogTheme.text,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            gradient: _PatrolDialogTheme.glassGradient,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _PatrolDialogTheme.borderSoft),
          ),
          child: SelectableText(
            value,
            style: const TextStyle(
              color: _PatrolDialogTheme.text,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
