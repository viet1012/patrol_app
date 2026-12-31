import 'package:flutter/material.dart';

import 'package:chuphinh/features/patrol/summary/widgets/theme/patrol_report_theme.dart';
import 'package:chuphinh/shared/widgets/glass_action_button.dart';

typedef _T = PatrolReportTokens;

class PatrolReportTableToolbar extends StatelessWidget {
  final TextEditingController searchController;
  final FocusNode? searchFocusNode;
  final bool canClear;
  final bool downloading;
  final VoidCallback onBack;
  final VoidCallback onReload;
  final VoidCallback onDownload;
  final VoidCallback onClear;
  final VoidCallback onColumns;

  /// Nút lọc trạng thái case: cùng hàng khi đủ rộng, không thì hàng dưới.
  final Widget statusFilter;

  /// Desktop: phân trang (không có thanh dưới); mobile: null.
  final Widget? pagination;

  /// Mobile: nút 36x36.
  final bool compact;

  const PatrolReportTableToolbar({
    super.key,
    required this.searchController,
    this.searchFocusNode,
    required this.canClear,
    required this.downloading,
    required this.onBack,
    required this.onReload,
    required this.onDownload,
    required this.onClear,
    required this.onColumns,
    required this.statusFilter,
    this.pagination,
    this.compact = false,
  });

  static const _hint = 'Search (stt, type, group, comment, PIC...)';
  static const double _searchMaxWidth = 520;

  /// Từ bề rộng này nút trạng thái + phân trang nằm cùng hàng với ô search.
  static const double _inlineStatusMinWidth = 1500;

  /// Lề nút kính trên desktop: ít lề dọc để nhường chỗ cho bảng.
  static const _glassPadding = EdgeInsets.symmetric(horizontal: 6, vertical: 2);

  @override
  Widget build(BuildContext context) {
    if (compact) return _withStatusRow(_buildCompact());

    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth >= _inlineStatusMinWidth
          ? _buildWide(inlineStatus: true)
          : _withStatusRow(_buildWide(inlineStatus: false)),
    );
  }

  Widget _withStatusRow(Widget toolbar) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        toolbar,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _T.s8, vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: statusFilter,
                ),
              ),
              if (pagination != null) pagination!,
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWide({required bool inlineStatus}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _T.s4),
      child: Row(
        children: [
          Tooltip(
            message: 'Back to home',
            child: GlassActionButton(
              icon: Icons.arrow_back_rounded,
              onTap: onBack,
              padding: _glassPadding,
            ),
          ),
          Tooltip(
            message: 'Reload',
            child: GlassActionButton(
              icon: Icons.refresh,
              onTap: onReload,
              padding: _glassPadding,
            ),
          ),
          _iconButton(
            tooltip: 'Download Excel',
            icon: Icons.download_rounded,
            onPressed: downloading ? null : onDownload,
            size: _T.tapTarget,
          ),
          _columnsButton(compact: false),
          const SizedBox(width: _T.s4),
          // Co giãn theo chỗ trống nhưng không quá 520.
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _searchMaxWidth),
                child: TextField(
                  controller: searchController,
                  focusNode: searchFocusNode,
                  decoration: InputDecoration(
                    hintText: '$_hint  ·  Ctrl+F',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(_T.r10),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: _T.s4),
          if (inlineStatus) statusFilter,
          _iconButton(
            tooltip: 'Clear filters',
            icon: Icons.cleaning_services,
            onPressed: canClear ? onClear : null,
            size: _T.tapTarget,
          ),
          const SizedBox(width: _T.s8),
          if (inlineStatus && pagination != null) pagination!,
          const SizedBox(width: _T.s8),
        ],
      ),
    );
  }

  Widget _buildCompact() {
    const glassPadding = EdgeInsets.symmetric(horizontal: 2);

    return Padding(
      padding: const EdgeInsets.all(_T.s4),
      child: Row(
        children: [
          Tooltip(
            message: 'Back to home',
            child: GlassActionButton(
              icon: Icons.arrow_back_rounded,
              onTap: onBack,
              size: 18,
              padding: glassPadding,
            ),
          ),
          Tooltip(
            message: 'Reload',
            child: GlassActionButton(
              icon: Icons.refresh,
              onTap: onReload,
              size: 18,
              padding: glassPadding,
            ),
          ),
          _iconButton(
            tooltip: 'Download Excel',
            icon: Icons.download_rounded,
            onPressed: downloading ? null : onDownload,
            size: _T.tapTargetCompact,
          ),
          _columnsButton(compact: true),
          const SizedBox(width: _T.s4),
          Expanded(
            child: TextField(
              controller: searchController,
              focusNode: searchFocusNode,
              style: const TextStyle(fontSize: _T.fsMd),
              decoration: InputDecoration(
                hintText: _hint,
                hintStyle: const TextStyle(fontSize: _T.fsMd),
                prefixIcon: const Icon(Icons.search, size: 18),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: _T.tapTargetCompact,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 9),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(_T.r10),
                ),
              ),
            ),
          ),
          _iconButton(
            tooltip: 'Clear filters',
            icon: Icons.cleaning_services,
            onPressed: canClear ? onClear : null,
            size: _T.tapTargetCompact,
          ),
        ],
      ),
    );
  }

  Widget _columnsButton({required bool compact}) {
    if (compact) {
      return _iconButton(
        tooltip: 'Columns: show / hide / reorder',
        icon: Icons.view_column_outlined,
        onPressed: onColumns,
        size: _T.tapTargetCompact,
      );
    }
    return Tooltip(
      message: 'Show / hide / reorder columns',
      child: TextButton.icon(
        onPressed: onColumns,
        icon: const Icon(Icons.view_column_outlined, size: 20),
        label: const Text('Columns'),
        style: TextButton.styleFrom(
          foregroundColor: _T.iconMuted,
          minimumSize: const Size(0, _T.tapTarget),
          padding: const EdgeInsets.symmetric(horizontal: _T.s8),
          textStyle: const TextStyle(
            fontSize: _T.fsMd,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _iconButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    required double size,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: size, height: size),
      icon: Icon(icon, size: size >= _T.tapTarget ? 22 : 20),
      color: _T.action,
      disabledColor: _T.textMuted,
    );
  }
}
