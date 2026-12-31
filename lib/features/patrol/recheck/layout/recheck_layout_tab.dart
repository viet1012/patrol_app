import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:chuphinh/core/api/patrol_report_api.dart';
import 'package:chuphinh/core/models/patrol_group.dart';
import 'package:chuphinh/core/models/patrol_report_model.dart';
import 'package:chuphinh/features/patrol/recheck/layout/machine_layout.dart';
import 'package:chuphinh/features/patrol/recheck/layout/machine_layout_view.dart';
import 'package:chuphinh/features/patrol/recheck/layout/recheck_pic_filter.dart';
import 'package:chuphinh/features/patrol/recheck/recheck_detail_page.dart';
import 'package:chuphinh/shared/widgets/common_ui_helper.dart';
import 'package:chuphinh/shared/widgets/error_display.dart';

/// Màu chữ PIC trên nền tối.
const Color _picColor = Color(0xFF7DD3FC);

/// Màu theo mức rủi ro cao nhất của máy.
Color _riskTone(int score) {
  if (score >= 4) return const Color(0xFFEF4444);
  if (score == 3) return const Color(0xFFF97316);
  return const Color(0xFFF5B83D);
}

/// Các report cần recheck của 1 máy (gom theo mã máy chuẩn hoá).
class _MachineGroup {
  final String key;
  final String label;
  final List<PatrolReportModel> reports = [];

  /// (layout, máy) khớp mã; rỗng = không có trong layout.
  final List<(MachineLayout, LayoutMachine)> hits;

  _MachineGroup({required this.key, required this.label, required this.hits});

  int get maxRisk => reports.fold(0, (m, r) {
    final s = CommonUI.riskToScore(r.riskTotal);
    return s > m ? s : m;
  });

  Color get color => _riskTone(maxRisk);

  String get areas => {
    for (final r in reports) r.area.trim(),
  }.where((a) => a.isNotEmpty).join(', ');

  /// PIC của các lỗi trên máy, người nhiều lỗi nhất trước.
  late final List<String> pics = () {
    final count = <String, int>{};
    for (final r in reports) {
      final p = r.responsiblePic;
      if (p != null) count[p] = (count[p] ?? 0) + 1;
    }
    return count.keys.toList()..sort((a, b) {
      final c = count[b]!.compareTo(count[a]!);
      return c != 0 ? c : a.compareTo(b);
    });
  }();

  /// Bản gọn cho bản đồ / chip: "Mr A" hoặc "Mr A +1"; null = chưa có PIC.
  String? get picShort => switch (pics.length) {
    0 => null,
    1 => pics.first,
    final n => '${pics.first} +${n - 1}',
  };

  /// Bản đủ cho thẻ / danh sách.
  String get picFull => pics.isEmpty ? 'Chưa có PIC' : pics.join(', ');
}

/// Tab "Layout máy" của màn Recheck: vị trí các máy đang chờ recheck trên
/// bản vẽ xưởng. Máy không có trong layout liệt kê ở dưới.
class RecheckLayoutTab extends StatefulWidget {
  final String accountCode;
  final String plant;
  final List<String> statuses;
  final PatrolGroup patrolGroup;

  /// Gọi khi có report được cập nhật (để màn cha tải lại bảng PIC).
  final VoidCallback? onChanged;

  const RecheckLayoutTab({
    super.key,
    required this.accountCode,
    required this.plant,
    required this.statuses,
    required this.patrolGroup,
    this.onChanged,
  });

  @override
  State<RecheckLayoutTab> createState() => RecheckLayoutTabState();
}

class RecheckLayoutTabState extends State<RecheckLayoutTab> {
  final GlobalKey<MachineLayoutViewState> _mapKey = GlobalKey();

  late Future<void> _future;
  List<MachineLayout> _layouts = const [];

  /// Khoá mã máy -> các vị trí trên layout (1 mã có thể có ở 2 xưởng).
  Map<String, List<(MachineLayout, LayoutMachine)>> _index = const {};
  List<PatrolReportModel> _reports = const [];
  List<(String, int)> _pics = const [];

  /// PIC đang lọc (khoá của [picKeyOf]); null = tất cả.
  String? _pic;

  /// Máy của các report qua bộ lọc PIC.
  List<_MachineGroup> _groups = const [];
  MachineLayout? _current;
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  void reload() {
    final future = _load();
    setState(() {
      _future = future;
    });
  }

  Future<void> _load() async {
    final results = await Future.wait<Object>([
      MachineLayout.loadAll(),
      PatrolReportApi.fetchReports(
        plant: widget.plant,
        type: widget.patrolGroup.name,
        afStatus: widget.statuses.join(','),
      ),
    ]);
    final layouts = results[0] as List<MachineLayout>;
    final reports = results[1] as List<PatrolReportModel>;

    final index = <String, List<(MachineLayout, LayoutMachine)>>{};
    for (final l in layouts) {
      for (final m in l.machines.values) {
        index.putIfAbsent(machineMatchKey(m.id), () => []).add((l, m));
      }
    }

    if (!mounted) return;
    setState(() {
      // Tab xưởng luôn đủ và theo thứ tự A, B, C.
      _layouts = [...layouts]..sort((a, b) => a.name.compareTo(b.name));
      _index = index;
      _reports = reports;
      _pics = countByPic(reports);
      // Tải lại vẫn giữ PIC đang lọc, trừ khi người đó đã hết lỗi.
      if (!_pics.any((p) => p.$1 == _pic)) _pic = null;
      _applyFilter();
    });
  }

  /// Gom máy theo PIC đang lọc và chọn xưởng (gọi trong setState).
  void _applyFilter() {
    final byKey = <String, _MachineGroup>{};
    for (final r in _reports) {
      if (_pic != null && picKeyOf(r) != _pic) continue;
      final raw = r.machine.trim();
      final code = machineMatchKey(raw);
      // Không đọc được mã: gom theo chuỗi gốc để vẫn liệt kê ở dưới.
      final key = code.isEmpty ? '#${raw.toUpperCase()}' : code;
      byKey
          .putIfAbsent(
            key,
            () => _MachineGroup(
              key: key,
              label: raw.isEmpty ? '(Không có mã máy)' : raw,
              hits: code.isEmpty ? const [] : (_index[code] ?? const []),
            ),
          )
          .reports
          .add(r);
    }

    final groups = byKey.values.toList()
      ..sort((a, b) {
        final c = b.maxRisk.compareTo(a.maxRisk);
        return c != 0 ? c : b.reports.length.compareTo(a.reports.length);
      });

    // Chọn sẵn xưởng nhiều máy cần recheck nhất.
    final hitCount = {for (final l in _layouts) l.id: 0};
    for (final g in groups) {
      for (final (l, _) in g.hits) {
        hitCount[l.id] = hitCount[l.id]! + 1;
      }
    }
    MachineLayout? busiest;
    for (final l in _layouts) {
      if (hitCount[l.id]! > (busiest == null ? 0 : hitCount[busiest.id]!)) {
        busiest = l;
      }
    }

    _groups = groups;
    final keep = _current == null
        ? null
        : _layouts.where((l) => l.id == _current!.id).firstOrNull;
    // Giữ xưởng đang xem (nếu còn máy), không thì xưởng đông nhất.
    _current = keep != null && hitCount[keep.id]! > 0 ? keep : busiest;
    _selectedId = null;
  }

  /// Lọc theo PIC rồi zoom vừa các máy còn lại.
  void _setPic(String? pic) {
    if (pic == _pic) return;
    setState(() {
      _pic = pic;
      _applyFilter();
    });
    // Chờ bản đồ nhận danh sách máy mới rồi mới zoom.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _mapKey.currentState?.fitMarkers();
    });
  }

  List<(_MachineGroup, LayoutMachine)> _onLayout(MachineLayout l) => [
    for (final g in _groups)
      for (final (hl, m) in g.hits)
        if (hl.id == l.id) (g, m),
  ];

  List<_MachineGroup> get _unmatched => [
    for (final g in _groups)
      if (g.hits.isEmpty) g,
  ];

  // ============================================================
  // ACTIONS
  // ============================================================

  /// Chọn máy: zoom tới + thẻ tóm tắt ở đáy bản đồ. Danh sách lỗi chỉ mở
  /// khi chạm thẻ, để bản đồ không bị bottom sheet che ngay trên điện thoại.
  void _select(LayoutMachine m, {bool zoom = true}) {
    setState(() => _selectedId = m.id);
    if (zoom) _mapKey.currentState?.focusMachine(m.id);
  }

  /// Tải lại: qua màn cha (để bảng PIC cũng mới), không có cha thì tự tải.
  void _refresh() {
    final parent = widget.onChanged;
    parent == null ? reload() : parent();
  }

  Future<void> _openUnmatchedSheet(List<_MachineGroup> items) async {
    final picked = await showModalBottomSheet<_MachineGroup>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: .5,
        minChildSize: .3,
        maxChildSize: .9,
        expand: false,
        builder: (context, scroll) => _SheetShell(
          header: _UnmatchedHeader(items: items),
          child: _unmatchedList(
            items,
            controller: scroll,
            onTap: (g) => Navigator.pop(context, g),
          ),
        ),
      ),
    );
    if (picked != null && mounted) _openSheet(picked);
  }

  Future<void> _openSheet(_MachineGroup g, {String? location}) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MachineReportsSheet(
        group: g,
        location: location,
        accountCode: widget.accountCode,
        patrolGroup: widget.patrolGroup,
      ),
    );
    if (!mounted) return;
    // Màn cha tải lại pivot -> tab được dựng lại và tự tải.
    if (changed == true) _refresh();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorDisplay(
            errorMessage: snap.error.toString(),
            onRetry: reload,
          );
        }
        if (_groups.isEmpty) {
          return _empty(
            Icons.task_alt_rounded,
            'Không có máy nào đang chờ recheck',
          );
        }

        final unmatched = _unmatched;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Chỉ 1 PIC: không có gì để lọc.
            if (_pics.length > 1) ...[
              RecheckPicFilterBar(
                pics: _pics,
                selected: _pic,
                onChanged: _setPic,
              ),
              const SizedBox(height: 6),
            ],
            if (_current != null) ...[
              _factoryBar(),
              const SizedBox(height: 6),
              _machineStrip(_current!),
              const SizedBox(height: 8),
              Expanded(child: _mapPanel(_current!)),
              // Điện thoại: chỉ 1 thanh gọn, chạm mở danh sách.
              if (unmatched.isNotEmpty) ...[
                const SizedBox(height: 8),
                _unmatchedBar(unmatched),
              ],
            ] else ...[
              // Không máy nào khớp layout: danh sách chiếm cả tab.
              Row(
                children: [
                  Expanded(child: _UnmatchedHeader(items: unmatched)),
                  _toolButton(Icons.refresh_rounded, 'Tải lại', _refresh),
                ],
              ),
              Expanded(child: _unmatchedList(unmatched, onTap: _openSheet)),
            ],
          ],
        );
      },
    );
  }

  Widget _empty(IconData icon, String text) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 44, color: Colors.white.withValues(alpha: .35)),
        const SizedBox(height: 10),
        Text(text, style: TextStyle(color: Colors.white.withValues(alpha: .6))),
      ],
    ),
  );

  /// Nút công cụ vuông 40px (đủ lớn cho ngón tay).
  Widget _toolButton(IconData icon, String tooltip, VoidCallback onTap) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      padding: EdgeInsets.zero,
      icon: Icon(icon, size: 22, color: Colors.white70),
    );
  }

  /// Tab xưởng A · B · C chia đều chiều ngang (vừa màn điện thoại).
  Widget _factoryBar() {
    return Row(
      children: [
        for (var i = 0; i < _layouts.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _FactoryChip(
              label: _layouts[i].shortName,
              count: _onLayout(_layouts[i]).length,
              selected: _layouts[i].id == _current?.id,
              onTap: () => setState(() {
                _current = _layouts[i];
                _selectedId = null;
              }),
            ),
          ),
        ],
      ],
    );
  }

  /// Cột nút nổi góc phải bản đồ.
  Widget _mapTools() {
    Widget btn(IconData icon, String tip, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: const Color(0xE6111827),
        shape: const CircleBorder(),
        elevation: 2,
        child: IconButton(
          tooltip: tip,
          onPressed: onTap,
          constraints: const BoxConstraints.tightFor(width: 40, height: 40),
          padding: EdgeInsets.zero,
          icon: Icon(icon, size: 20, color: Colors.white),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(
          Icons.center_focus_strong_rounded,
          'Vùng cần recheck',
          () => _mapKey.currentState?.fitMarkers(),
        ),
        btn(
          Icons.zoom_out_map_rounded,
          'Toàn bộ xưởng',
          () => _mapKey.currentState?.resetView(),
        ),
        // Tải lại cả layout từ BE (vừa xuất lại bên backlog-web).
        btn(Icons.refresh_rounded, 'Tải lại', () {
          MachineLayout.clearCache();
          _refresh();
        }),
      ],
    );
  }

  /// Dải máy của xưởng đang xem: chạm để zoom tới máy.
  Widget _machineStrip(MachineLayout l) {
    final items = _onLayout(l);
    if (items.isEmpty) {
      return SizedBox(
        height: 36,
        child: Center(
          child: Text(
            'Xưởng này không có máy cần recheck',
            style: TextStyle(color: Colors.white.withValues(alpha: .55)),
          ),
        ),
      );
    }
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final (g, m) = items[i];
          final selected = m.id == _selectedId;
          return InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _select(m),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: g.color.withValues(alpha: selected ? .35 : .12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: g.color.withValues(alpha: selected ? 1 : .6),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    m.id,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  if (g.picShort != null) ...[
                    const SizedBox(width: 6),
                    Text(
                      g.picShort!,
                      style: const TextStyle(color: _picColor, fontSize: 12),
                    ),
                  ],
                  const SizedBox(width: 6),
                  _CountDot(count: g.reports.length, color: g.color),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _mapPanel(MachineLayout l) {
    final items = _onLayout(l);
    (_MachineGroup, LayoutMachine)? selected;
    for (final e in items) {
      if (e.$2.id == _selectedId) selected = e;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: MachineLayoutViewState.panelColor,
          border: Border.all(color: Colors.white.withValues(alpha: .15)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: MachineLayoutView(
                key: _mapKey,
                layout: l,
                selectedId: _selectedId,
                markers: [
                  for (final (g, m) in items)
                    LayoutMarker(
                      machine: m,
                      count: g.reports.length,
                      color: g.color,
                      pic: g.picShort,
                    ),
                ],
                onTapMarker: (mk) => _select(mk.machine, zoom: false),
                onTapEmpty: () {
                  if (_selectedId != null) setState(() => _selectedId = null);
                },
              ),
            ),
            // Tiêu đề + chú thích (nền tối, đọc rõ trên bản vẽ sáng).
            Positioned(
              left: 8,
              top: 8,
              right: 60,
              child: IgnorePointer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xE6111827),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        // Không lấy được từ BE: báo đang xem bản trong app
                        // (có thể cũ hơn layout bên backlog-web).
                        '${l.title.isEmpty ? l.name : l.title}'
                        '${l.remote ? '' : ' · bản dự phòng'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const _Legend(),
                  ],
                ),
              ),
            ),
            Positioned(right: 8, top: 8, child: _mapTools()),
            // Thẻ máy đang chọn ở đáy bản đồ; chạm để xem danh sách lỗi.
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, .3),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: selected == null
                    ? const _MapHint(key: ValueKey('hint'))
                    : _SelectedCard(
                        key: ValueKey(selected.$2.id),
                        group: selected.$1,
                        machineId: selected.$2.id,
                        onOpen: () =>
                            _openSheet(selected!.$1, location: selected.$2.id),
                        onClose: () => setState(() => _selectedId = null),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Thanh gọn "Không có trong layout"; chạm mở danh sách.
  Widget _unmatchedBar(List<_MachineGroup> items) {
    return Material(
      color: Colors.black.withValues(alpha: .22),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openUnmatchedSheet(items),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: .08)),
          ),
          child: Row(
            children: [
              Expanded(child: _UnmatchedHeader(items: items)),
              const Padding(
                padding: EdgeInsets.only(right: 10),
                child: Icon(Icons.expand_less_rounded, color: Colors.white54),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _unmatchedList(
    List<_MachineGroup> items, {
    required ValueChanged<_MachineGroup> onTap,
    ScrollController? controller,
  }) {
    return ListView.separated(
      controller: controller,
      padding: EdgeInsets.fromLTRB(
        8,
        4,
        8,
        8 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: items.length,
      separatorBuilder: (_, __) =>
          Divider(height: 1, color: Colors.white.withValues(alpha: .06)),
      itemBuilder: (_, i) {
        final g = items[i];
        return ListTile(
          minVerticalPadding: 10,
          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
          leading: _CountDot(count: g.reports.length, color: g.color, size: 28),
          title: Text(
            g.label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text.rich(
            TextSpan(
              text: g.picFull,
              style: const TextStyle(color: _picColor),
              children: [
                if (g.areas.isNotEmpty)
                  TextSpan(
                    text: ' · ${g.areas}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: .55),
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          trailing: const Icon(
            Icons.chevron_right_rounded,
            color: Colors.white38,
          ),
          onTap: () => onTap(g),
        );
      },
    );
  }
}

// ============================================================
// SMALL WIDGETS
// ============================================================

/// Khung bottom sheet tối: tay nắm + header + nội dung cuộn.
class _SheetShell extends StatelessWidget {
  final Widget header;
  final Widget child;

  const _SheetShell({required this.header, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF111827),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          header,
          Divider(height: 1, color: Colors.white.withValues(alpha: .08)),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _UnmatchedHeader extends StatelessWidget {
  final List<_MachineGroup> items;

  const _UnmatchedHeader({required this.items});

  @override
  Widget build(BuildContext context) {
    final total = items.fold<int>(0, (s, g) => s + g.reports.length);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      child: Row(
        children: [
          const Icon(
            Icons.location_off_outlined,
            size: 18,
            color: Colors.amberAccent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Không có trong layout · ${items.length} máy / $total lỗi',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapHint extends StatelessWidget {
  const _MapHint({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomLeft,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xE6111827),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'Chạm vào máy để xem lỗi · 2 ngón để zoom',
            style: TextStyle(color: Colors.white70, fontSize: 11.5),
          ),
        ),
      ),
    );
  }
}

/// Thẻ tóm tắt máy đang chọn (đáy bản đồ).
class _SelectedCard extends StatelessWidget {
  final _MachineGroup group;
  final String machineId;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  const _SelectedCard({
    super.key,
    required this.group,
    required this.machineId,
    required this.onOpen,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final g = group;
    return Material(
      color: const Color(0xF0111827),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: g.color.withValues(alpha: .7)),
          ),
          child: Row(
            children: [
              Icon(Icons.place_rounded, color: g.color, size: 26),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      machineId,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'PIC: ${g.picFull}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _picColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      [
                        '${g.reports.length} lỗi',
                        if (g.areas.isNotEmpty) g.areas,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .6),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Xem',
                style: TextStyle(color: g.color, fontWeight: FontWeight.w700),
              ),
              Icon(Icons.chevron_right_rounded, color: g.color),
              IconButton(
                tooltip: 'Bỏ chọn',
                onPressed: onClose,
                constraints: const BoxConstraints.tightFor(
                  width: 40,
                  height: 40,
                ),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: Colors.white54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FactoryChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _FactoryChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF38BDF8).withValues(alpha: .2)
              : Colors.white.withValues(alpha: .06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? const Color(0xFF38BDF8)
                : Colors.white.withValues(alpha: .12),
          ),
        ),
        // Xưởng không có máy cần recheck: mờ đi nhưng vẫn mở xem được.
        child: Opacity(
          opacity: count == 0 && !selected ? .45 : 1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : Colors.white70,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _CountDot(
                count: count,
                color: count == 0
                    ? Colors.white24
                    : const Color(0xFF38BDF8).withValues(alpha: .9),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountDot extends StatelessWidget {
  final int count;
  final Color color;
  final double size;

  const _CountDot({required this.count, required this.color, this.size = 20});

  @override
  Widget build(BuildContext context) {
    // Không dùng Container(alignment:) : với bề ngang bị chặn (ListTile
    // leading) nó giãn hết cỡ -> ListTile assert "leading consumes the
    // entire tile width". Center(widthFactor/heightFactor: 1) luôn co theo
    // chữ, minWidth/minHeight giữ hình tròn.
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: size, minHeight: size),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(size / 2),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              '$count',
              style: TextStyle(
                color: Colors.white,
                fontSize: size * .55,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(t, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xE6111827),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          item(_riskTone(4), 'IV–V'),
          const SizedBox(width: 10),
          item(_riskTone(3), 'III'),
          const SizedBox(width: 10),
          item(_riskTone(1), 'I–II'),
        ],
      ),
    );
  }
}

/// Danh sách lỗi của 1 máy; chạm để mở màn recheck chi tiết.
class _MachineReportsSheet extends StatefulWidget {
  final _MachineGroup group;
  final String? location;
  final String accountCode;
  final PatrolGroup patrolGroup;

  const _MachineReportsSheet({
    required this.group,
    required this.location,
    required this.accountCode,
    required this.patrolGroup,
  });

  @override
  State<_MachineReportsSheet> createState() => _MachineReportsSheetState();
}

class _MachineReportsSheetState extends State<_MachineReportsSheet> {
  Future<void> _open(PatrolReportModel r) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RecheckDetailPage(
          accountCode: widget.accountCode,
          patrolGroup: widget.patrolGroup,
          report: r,
        ),
      ),
    );
    // Đã cập nhật: đóng sheet, tab tải lại vị trí máy.
    if (result == true && mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final reports = [...g.reports]
      ..sort(
        (a, b) => CommonUI.riskToScore(
          b.riskTotal,
        ).compareTo(CommonUI.riskToScore(a.riskTotal)),
      );
    final date = DateFormat('dd/MM/yyyy');

    return DraggableScrollableSheet(
      initialChildSize: .55,
      minChildSize: .3,
      maxChildSize: .9,
      expand: false,
      builder: (context, scroll) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF111827),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Icon(
                    widget.location == null
                        ? Icons.location_off_outlined
                        : Icons.place_rounded,
                    color: g.color,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'PIC: ${g.picFull}',
                          style: const TextStyle(
                            color: _picColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          [
                            if (g.areas.isNotEmpty) g.areas,
                            widget.location == null
                                ? 'Không có trong layout'
                                : 'Vị trí: ${widget.location}',
                          ].join(' · '),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: .55),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _CountDot(count: reports.length, color: g.color, size: 26),
                ],
              ),
            ),
            Divider(height: 1, color: Colors.white.withValues(alpha: .08)),
            Expanded(
              child: ListView.separated(
                controller: scroll,
                padding: EdgeInsets.fromLTRB(
                  12,
                  12,
                  12,
                  12 + MediaQuery.paddingOf(context).bottom,
                ),
                itemCount: reports.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final r = reports[i];
                  final tone = _riskTone(CommonUI.riskToScore(r.riskTotal));
                  return Material(
                    color: Colors.white.withValues(alpha: .05),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _open(r),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'No.${r.stt}',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tone.withValues(alpha: .18),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: tone.withValues(alpha: .7),
                                    ),
                                  ),
                                  child: Text(
                                    r.riskTotal.isEmpty ? '-' : r.riskTotal,
                                    style: TextStyle(
                                      color: tone,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    r.responsiblePic ?? 'Chưa có PIC',
                                    textAlign: TextAlign.end,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _picColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              r.comment,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                              ),
                            ),
                            if (r.dueDate != null || r.area.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                [
                                  if (r.area.isNotEmpty) r.area,
                                  if (r.dueDate != null)
                                    'Hạn: ${date.format(r.dueDate!)}',
                                ].join(' · '),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: .5),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
