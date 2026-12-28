import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import 'package:chuphinh/core/api/fixed_asset_backend.dart';
import 'package:chuphinh/core/api/patrol_report_download_api.dart'
    show downloadExcelBytes;
import 'package:chuphinh/core/models/fixed_asset_summary.dart';
import 'package:chuphinh/features/fixed_asset/fixed_asset_audit_flow.dart'
    show fixedAssetErrorText;
import 'package:chuphinh/features/fixed_asset/fixed_asset_location.dart';
import 'package:chuphinh/features/fixed_asset/summary/fixed_asset_summary_nav.dart';
import 'package:chuphinh/features/fixed_asset/summary/fixed_asset_summary_strings.dart';
import 'package:chuphinh/features/fixed_asset/summary/widgets/fixed_asset_summary_table.dart';
import 'package:chuphinh/features/fixed_asset/summary/widgets/fixed_asset_summary_widgets.dart';
import 'package:chuphinh/shared/widgets/common_ui_helper.dart';
import 'package:chuphinh/shared/widgets/glass_action_button.dart';

/// Loại máy cần xử lý (tab của [FixedAssetSummaryPendingScreen]).
enum FixedAssetPendingKind { unaudited, pendingQr }

/// Máy của một PIC trong tab đang xem.
class _PicGroup {
  final String key;
  final String name;
  final List<FixedAssetPendingMachine> machines;

  _PicGroup(this.key, this.name) : machines = [];
}

/// Danh sách máy cần xử lý của mọi PIC trong kỳ: "Chưa kiểm" / "Chờ thay
/// QR", gom theo PIC (mặc định thu gọn = bảng tổng hợp số máy mỗi PIC, bấm
/// để xem máy). Xuất Excel cả 2 danh sách.
class FixedAssetSummaryPendingScreen extends StatefulWidget {
  final FixedAssetSummaryNav nav;
  final FixedAssetPeriod period;
  final FixedAssetPendingKind initialKind;
  final FixedAssetBackend api;

  const FixedAssetSummaryPendingScreen({
    super.key,
    required this.nav,
    required this.period,
    required this.initialKind,
    this.api = const FixedAssetBackend(),
  });

  @override
  State<FixedAssetSummaryPendingScreen> createState() =>
      _FixedAssetSummaryPendingScreenState();
}

class _FixedAssetSummaryPendingScreenState
    extends State<FixedAssetSummaryPendingScreen> {
  static const double _mobileWidth = 600;
  static final DateFormat _time = DateFormat('dd/MM HH:mm');

  List<FixedAssetPendingMachine>? _machines;
  bool _loading = true;
  bool _exporting = false;
  String? _error;
  int _req = 0;

  late FixedAssetPendingKind _kind = widget.initialKind;

  /// PIC đang mở (key nhóm), dùng chung 2 tab.
  final Set<String> _expanded = {};

  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// [silent]: giữ danh sách cũ tới khi có dữ liệu mới.
  Future<void> _load({bool silent = false}) async {
    final req = ++_req;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final machines = await widget.api.fetchSummaryPendingMachines(
        period: widget.period.key,
      );
      if (!mounted || req != _req) return;
      setState(() {
        _machines = machines;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || req != _req) return;
      setState(() {
        _loading = false;
        if (!silent || _machines == null) _error = fixedAssetErrorText(error);
      });
    }
  }

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await widget.api.exportSummaryPendingMachines(
        period: widget.period.key,
      );
      downloadExcelBytes(
        bytes,
        FixedAssetSummaryStrings.pendingFileName(widget.period.key),
      );
      if (!mounted) return;
      CommonUI.showSuccessSnack(
        context,
        message: FixedAssetSummaryStrings.exportDone,
      );
    } catch (error) {
      if (!mounted) return;
      CommonUI.showWarning(
        context: context,
        title: FixedAssetSummaryStrings.exportFailed,
        message: fixedAssetErrorText(error),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _openReplace() {
    widget.nav.openReplace(context).then((_) {
      if (mounted) _load(silent: true);
    });
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted && value != _query) setState(() => _query = value);
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() => _query = '');
  }

  void _toggle(String key) => setState(() {
    if (!_expanded.remove(key)) _expanded.add(key);
  });

  static bool _isKind(FixedAssetPendingKind kind, FixedAssetPendingMachine m) =>
      m.audited == (kind == FixedAssetPendingKind.pendingQr);

  int _countOf(FixedAssetPendingKind kind) =>
      (_machines ?? const []).where((m) => _isKind(kind, m)).length;

  /// Nhóm PIC của tab đang xem, đã lọc theo ô tìm: nhiều máy trước, "Chưa có
  /// PIC" cuối.
  List<_PicGroup> _groups() {
    final query = _query.trim().toLowerCase();
    final byPic = <String, _PicGroup>{};
    for (final m in _machines ?? const <FixedAssetPendingMachine>[]) {
      if (!_isKind(_kind, m) || !m.matches(query)) continue;
      (byPic[m.pic] ??= _PicGroup(m.pic, m.picName)).machines.add(m);
    }
    return byPic.values.toList()..sort((a, b) {
      if (a.key.isEmpty != b.key.isEmpty) return a.key.isEmpty ? 1 : -1;
      final byCount = b.machines.length.compareTo(a.machines.length);
      return byCount != 0 ? byCount : a.name.compareTo(b.name);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FixedAssetSummaryColors.appBar,
      appBar: AppBar(
        backgroundColor: FixedAssetSummaryColors.appBar,
        centerTitle: false,
        titleSpacing: 4,
        leading: GlassActionButton(
          icon: Icons.arrow_back_rounded,
          onTap: () => Navigator.pop(context),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              FixedAssetSummaryStrings.pendingTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              widget.period.label,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
        actions: [
          _buildExportButton(),
          IconButton(
            tooltip: FixedAssetSummaryStrings.refresh,
            onPressed: _loading ? null : () => _load(silent: _machines != null),
            color: Colors.white,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Container(
        decoration: FixedAssetSummaryColors.background,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final mobile = constraints.maxWidth < _mobileWidth;
            final groups = _groups();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: _buildToolbar(groups, mobile),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: mobile ? 0 : 16),
                    child: RefreshIndicator(
                      color: FixedAssetSummaryColors.accent,
                      // Bảng có thể nằm trong cuộn ngang.
                      notificationPredicate: (n) =>
                          n.metrics.axis == Axis.vertical,
                      onRefresh: () => _load(silent: true),
                      child: _buildContent(groups, mobile),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildExportButton() {
    final enabled = !_exporting && (_machines?.isNotEmpty ?? false);
    return TextButton.icon(
      onPressed: enabled ? _export : null,
      style: TextButton.styleFrom(
        foregroundColor: FixedAssetSummaryColors.green,
        disabledForegroundColor: Colors.white38,
      ),
      icon: _exporting
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: FixedAssetSummaryColors.green,
              ),
            )
          : const Icon(Icons.file_download_outlined, size: 20),
      label: const Text(
        FixedAssetSummaryStrings.exportExcel,
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
    );
  }

  /// 2 chip loại máy + mở / thu gọn tất cả (+ "Thay QR") + ô tìm.
  Widget _buildToolbar(List<_PicGroup> groups, bool mobile) {
    final allOpen =
        groups.isNotEmpty && groups.every((g) => _expanded.contains(g.key));
    final search = FixedAssetCompactSearchField(
      controller: _searchController,
      hint: FixedAssetSummaryStrings.searchPending,
      onChanged: _onSearchChanged,
      onClear: _clearSearch,
      height: mobile ? 40 : 32,
    );
    final buttons = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final kind in FixedAssetPendingKind.values) _kindChip(kind),
        // Đang tìm: mọi nhóm tự mở.
        if (groups.isNotEmpty && _query.trim().isEmpty)
          _action(
            icon: allOpen
                ? Icons.unfold_less_rounded
                : Icons.unfold_more_rounded,
            label: allOpen
                ? FixedAssetSummaryStrings.collapseAll
                : FixedAssetSummaryStrings.expandAll,
            onTap: () => setState(() {
              allOpen
                  ? _expanded.clear()
                  : _expanded.addAll(groups.map((g) => g.key));
            }),
          ),
        if (_kind == FixedAssetPendingKind.pendingQr)
          _action(
            icon: Icons.qr_code_scanner_rounded,
            label: FixedAssetSummaryStrings.openReplace,
            onTap: _openReplace,
          ),
      ],
    );
    if (mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [buttons, const SizedBox(height: 8), search],
      );
    }
    return Row(
      children: [
        Expanded(child: buttons),
        const SizedBox(width: 12),
        SizedBox(width: 260, child: search),
      ],
    );
  }

  Widget _action({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) => TextButton.icon(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: FixedAssetSummaryColors.accent,
      visualDensity: VisualDensity.compact,
    ),
    icon: Icon(icon, size: 18),
    label: Text(label, style: const TextStyle(fontSize: 13)),
  );

  Widget _kindChip(FixedAssetPendingKind kind) {
    final label = switch (kind) {
      FixedAssetPendingKind.unaudited =>
        FixedAssetSummaryStrings.filterUnaudited,
      FixedAssetPendingKind.pendingQr => FixedAssetSummaryStrings.pendingQr,
    };
    final selected = _kind == kind;
    const accent = FixedAssetSummaryColors.accent;
    return Material(
      color: selected ? accent.withValues(alpha: .18) : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? accent : Colors.white.withValues(alpha: .2),
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => setState(() => _kind = kind),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            _machines == null
                ? label
                : FixedAssetSummaryStrings.filterCount(label, _countOf(kind)),
            style: TextStyle(
              color: selected ? accent : Colors.white.withValues(alpha: .75),
              fontSize: 13,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(List<_PicGroup> groups, bool mobile) {
    if (_machines == null && _loading) {
      return const FixedAssetSkeletonRows(rowHeight: 40);
    }
    if (_machines == null) {
      return FixedAssetSummaryMessage(
        icon: Icons.cloud_off_rounded,
        color: Colors.redAccent,
        text: FixedAssetSummaryStrings.loadFailed,
        detail: _error,
        onRetry: () => _load(),
      );
    }
    if (groups.isEmpty) {
      return const FixedAssetSummaryMessage(
        icon: Icons.search_off_rounded,
        color: Colors.white54,
        text: FixedAssetSummaryStrings.noMachine,
      );
    }

    // Nhóm và máy của nhóm đang mở, trải phẳng cho list lazy.
    final searching = _query.trim().isNotEmpty;
    final rows = <Object>[];
    for (final group in groups) {
      rows.add(group);
      if (searching || _expanded.contains(group.key)) {
        rows.addAll(group.machines);
      }
    }

    if (mobile) {
      return ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: rows.length,
        itemBuilder: (context, index) => switch (rows[index]) {
          final _PicGroup group => Container(
            height: 44,
            color: FixedAssetSummaryColors.accent.withValues(alpha: .10),
            margin: const EdgeInsets.only(bottom: 1),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _groupTitle(group, searching),
          ),
          final row => _mobileItem(row as FixedAssetPendingMachine),
        },
      );
    }
    return FixedAssetSummaryTable(
      columns: _kind == FixedAssetPendingKind.unaudited
          ? _unauditedColumns
          : _pendingQrColumns,
      headerHeight: 32,
      rowCount: rows.length,
      rowBuilder: (index) => switch (rows[index]) {
        final _PicGroup group => FixedAssetSummaryTableRow.group(
          _groupTitle(group, searching),
        ),
        final row => FixedAssetSummaryTableRow(
          _cells(row as FixedAssetPendingMachine),
        ),
      },
    );
  }

  /// "▾ {PIC} · {email}" | "{n} máy"; bấm mở / thu gọn (đang tìm: luôn mở).
  Widget _groupTitle(_PicGroup group, bool searching) {
    final open = searching || _expanded.contains(group.key);
    return MouseRegion(
      cursor: searching ? MouseCursor.defer : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: searching ? null : () => _toggle(group.key),
        child: SizedBox.expand(
          child: Row(
            children: [
              Icon(
                open ? Icons.arrow_drop_down_rounded : Icons.arrow_right_rounded,
                color: FixedAssetSummaryColors.accent,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: group.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                    children: [
                      if (group.key.isNotEmpty)
                        TextSpan(
                          text: ' · ${group.key}',
                          style: const TextStyle(
                            color: FixedAssetSummaryColors.muted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${group.machines.length} ${FixedAssetSummaryStrings.machineUnit}',
                style: TextStyle(
                  color: _kind == FixedAssetPendingKind.pendingQr
                      ? FixedAssetSummaryColors.orange
                      : FixedAssetSummaryColors.accent,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const List<FixedAssetSummaryTableColumn> _unauditedColumns = [
    FixedAssetSummaryTableColumn(FixedAssetSummaryStrings.colMachineCode, 110),
    FixedAssetSummaryTableColumn(FixedAssetSummaryStrings.colMachineName, 260),
    FixedAssetSummaryTableColumn(FixedAssetSummaryStrings.colLocation, 260),
  ];

  static const List<FixedAssetSummaryTableColumn> _pendingQrColumns = [
    FixedAssetSummaryTableColumn(FixedAssetSummaryStrings.colMachineCode, 100),
    FixedAssetSummaryTableColumn(FixedAssetSummaryStrings.colMachineName, 200),
    FixedAssetSummaryTableColumn(FixedAssetSummaryStrings.colActual, 170),
    FixedAssetSummaryTableColumn(FixedAssetSummaryStrings.colOnQr, 170),
    FixedAssetSummaryTableColumn(FixedAssetSummaryStrings.colAuditor, 160),
    FixedAssetSummaryTableColumn(FixedAssetSummaryStrings.colTime, 100),
  ];

  List<Widget> _cells(FixedAssetPendingMachine m) {
    final auditedAt = m.auditedAt;
    return [
      _text(m.machineCode, weight: FontWeight.w800),
      _text(fixedAssetDash(m.machineName), color: Colors.white70),
      _text(fixedAssetDash(m.locationLabel)),
      if (_kind == FixedAssetPendingKind.pendingQr) ...[
        _text(
          fixedAssetDash(m.qrLocation),
          color: FixedAssetSummaryColors.orange,
        ),
        _text(fixedAssetDash(m.auditUserName)),
        _text(auditedAt == null ? '-' : _time.format(auditedAt)),
      ],
    ];
  }

  Widget _text(
    String text, {
    FontWeight weight = FontWeight.w600,
    Color color = Colors.white,
  }) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(color: color, fontSize: 14, fontWeight: weight),
  );

  /// Mobile: mã + tên; dòng dưới vị trí thực tế (+ vị trí trên QR, cam).
  Widget _mobileItem(FixedAssetPendingMachine m) {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 8, 14, 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: .06)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _text(m.machineCode, weight: FontWeight.w800),
              const SizedBox(width: 8),
              Expanded(
                child: _text(
                  fixedAssetDash(m.machineName),
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text.rich(
            TextSpan(
              text: fixedAssetDash(m.locationLabel),
              children: [
                if (_kind == FixedAssetPendingKind.pendingQr)
                  TextSpan(
                    text:
                        ' · ${FixedAssetSummaryStrings.qrAt(fixedAssetDash(m.qrLocation))}',
                    style: const TextStyle(
                      color: FixedAssetSummaryColors.orange,
                    ),
                  ),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: FixedAssetSummaryColors.muted,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}
