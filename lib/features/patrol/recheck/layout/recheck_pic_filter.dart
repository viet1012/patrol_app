import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import 'package:chuphinh/core/models/patrol_report_model.dart';

/// Khoá lọc cho report chưa có PIC (null = tất cả PIC).
const String kNoPic = '';

/// Khoá lọc của 1 report: tên PIC chịu trách nhiệm, hoặc [kNoPic].
String picKeyOf(PatrolReportModel r) => r.responsiblePic ?? kNoPic;

/// Số lỗi theo PIC, nhiều lỗi nhất trước; "chưa có PIC" luôn ở cuối.
List<(String, int)> countByPic(Iterable<PatrolReportModel> reports) {
  final count = <String, int>{};
  for (final r in reports) {
    final k = picKeyOf(r);
    count[k] = (count[k] ?? 0) + 1;
  }
  return [for (final e in count.entries) (e.key, e.value)]..sort((a, b) {
    if ((a.$1 == kNoPic) != (b.$1 == kNoPic)) return a.$1 == kNoPic ? 1 : -1;
    final c = b.$2.compareTo(a.$2);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
}

/// Hàng nút lọc theo PIC: "Tất cả · Mr A · Mr B…" kèm số lỗi. Bấm lại nút
/// đang chọn = bỏ lọc.
class RecheckPicFilterBar extends StatelessWidget {
  final List<(String, int)> pics;

  /// null = tất cả.
  final String? selected;
  final ValueChanged<String?> onChanged;

  const RecheckPicFilterBar({
    super.key,
    required this.pics,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final total = pics.fold<int>(0, (s, p) => s + p.$2);
    return SizedBox(
      height: 34,
      // Máy tính: kéo ngang được bằng chuột (mặc định web chỉ cho cảm ứng).
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          scrollbars: false,
          dragDevices: PointerDeviceKind.values.toSet(),
        ),
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            _chip('Tất cả PIC', total, null),
            for (final (name, count) in pics)
              _chip(name == kNoPic ? 'Chưa có PIC' : name, count, name),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, int count, String? key) {
    const accent = Color(0xFF7DD3FC);
    final on = key == selected;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: on,
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: () => onChanged(on ? null : key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: on ? accent : Colors.white.withValues(alpha: .06),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                color: on ? accent : Colors.white.withValues(alpha: .18),
              ),
            ),
            child: Text.rich(
              TextSpan(
                text: label,
                children: [
                  TextSpan(
                    text: '  $count lỗi',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: on ? const Color(0xFF334155) : Colors.white54,
                    ),
                  ),
                ],
              ),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: on ? const Color(0xFF0F172A) : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
