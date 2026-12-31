import 'package:flutter/material.dart';

import 'package:chuphinh/features/patrol/summary/core/patrol_report_case_status.dart';
import 'package:chuphinh/features/patrol/summary/widgets/theme/patrol_report_theme.dart';

typedef _T = PatrolReportTokens;

/// Nút lọc case: Total / Open / Wait HSE / Closed + số case (Total = tổng 3
/// nhóm). Bấm Total hoặc bấm lại nút đang chọn để bỏ lọc.
class PatrolReportStatusFilter extends StatelessWidget {
  final Map<PatrolReportCaseStatus, int> counts;
  final PatrolReportCaseStatus? selected;

  /// Không lọc trạng thái nào: nút Total sáng.
  final bool allSelected;

  /// Số case đã tải, mọi ngày / mọi bộ lọc (tooltip của Total).
  final int grandTotal;
  final ValueChanged<PatrolReportCaseStatus> onTap;
  final VoidCallback onTapAll;

  const PatrolReportStatusFilter({
    super.key,
    required this.counts,
    required this.selected,
    required this.allSelected,
    required this.grandTotal,
    required this.onTap,
    required this.onTapAll,
  });

  static Color _color(PatrolReportCaseStatus status) => switch (status) {
    PatrolReportCaseStatus.open => Colors.orangeAccent,
    PatrolReportCaseStatus.waitHse => _T.accent,
    PatrolReportCaseStatus.closed => _T.action,
  };

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold(0, (sum, n) => sum + n);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _button(
            label: 'Total ($total)',
            tooltip:
                'Cases in the current date range and filters '
                '($grandTotal in all dates)',
            on: allSelected,
            color: _T.textPrimary,
            onTap: onTapAll,
          ),
          for (final status in PatrolReportCaseStatus.values)
            _button(
              label: '${status.label} (${counts[status] ?? 0})',
              tooltip: status.tooltip,
              on: status == selected,
              color: _color(status),
              onTap: () => onTap(status),
              icon: status == selected
                  ? Icon(Icons.close_rounded, size: 14, color: _color(status))
                  : _dot(_color(status)),
            ),
        ],
      ),
    );
  }

  static Widget _dot(Color color) => Container(
    width: 8,
    height: 8,
    margin: const EdgeInsets.symmetric(horizontal: 3),
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  Widget _button({
    required String label,
    required String tooltip,
    required bool on,
    required Color color,
    required VoidCallback onTap,
    Widget? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(_T.rPill),
            onTap: onTap,
            child: Ink(
              height: _T.tapTargetCompact,
              padding: const EdgeInsets.symmetric(horizontal: _T.s12),
              decoration: BoxDecoration(
                color: on ? color.withValues(alpha: .28) : _T.glass,
                borderRadius: BorderRadius.circular(_T.rPill),
                border: Border.all(color: on ? color : _T.glassBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[icon, const SizedBox(width: 5)],
                  Text(
                    label,
                    style: const TextStyle(
                      color: _T.textPrimary,
                      fontSize: _T.fsMd,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
