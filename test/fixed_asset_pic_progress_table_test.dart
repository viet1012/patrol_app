import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chuphinh/core/models/fixed_asset_summary.dart';
import 'package:chuphinh/features/fixed_asset/summary/widgets/fixed_asset_summary_widgets.dart';

FixedAssetSummaryPicRow _row(String? pic, int audited, int total) =>
    FixedAssetSummaryPicRow(
      pic: pic,
      isTotal: false,
      total: total,
      audited: audited,
      months: const [],
    );

void main() {
  for (final (label, width, wide, compact) in [
    ('máy tính', 1200.0, true, false),
    ('máy tính bảng', 700.0, false, false),
    ('điện thoại', 340.0, false, true),
  ]) {
    testWidgets('$label: % cạnh tên PIC, chưa kiểm đủ lên đầu', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: FixedAssetPicProgressTable(
                title: 'Tiến độ theo PIC',
                rows: [
                  _row(null, 0, 5),
                  _row('phu.ho', 229, 243),
                  _row('ngo.huong', 4, 4),
                  _row('trieu.ngo', 99, 99),
                  _row('huyanh.nguyen', 2, 3),
                  _row('tuan.phan', 0, 2),
                ],
                planPct: 100,
                period: const FixedAssetPeriod(2026, 4),
                today: DateTime(2026, 12, 31),
                wide: wide,
                compact: compact,
                nameOf: (r) => r.pic ?? 'Chưa có PIC',
                onOpen: (_) {},
              ),
            ),
          ),
        ),
      );

      // % thấp trước; cùng 100% thì nhiều máy trước; "Chưa có PIC" cuối.
      final tops = [
        for (final name in [
          'tuan.phan',
          'huyanh.nguyen',
          'phu.ho',
          'trieu.ngo',
          'ngo.huong',
          'Chưa có PIC',
        ])
          tester.getTopLeft(find.text(name)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(tops.toSet().length, tops.length);

      // Tick chỉ ở PIC đã kiểm đủ, cùng dòng với tên.
      final ticks = find.byIcon(Icons.check_circle_rounded);
      expect(ticks, findsNWidgets(2));
      for (final (i, name) in ['trieu.ngo', 'ngo.huong'].indexed) {
        final tick = tester.getRect(ticks.at(i));
        final text = tester.getRect(find.text(name));
        expect(tick.left, greaterThanOrEqualTo(text.right));
        expect((tick.center.dy - text.center.dy).abs(), lessThan(4));
      }

      // % nằm giữa tên và số đã kiểm, cùng dòng.
      final name = tester.getRect(find.text('phu.ho'));
      final pct = tester.getRect(find.text('94.2%'));
      final audited = tester.getRect(find.text('229/243', findRichText: true));
      expect(pct.left, greaterThanOrEqualTo(name.right));
      expect(pct.right, lessThan(audited.left));
      expect((pct.center.dy - name.center.dy).abs(), lessThan(4));
      if (wide) {
        expect(pct.right, lessThan(tester.getRect(find.text('243')).left));
      }

      // Nút lọc: bật = chỉ còn PIC chưa đủ, tắt = hiện lại tất cả.
      final button = find.text(compact ? 'Chưa đủ (4)' : 'Chưa kiểm đủ (4)');
      await tester.tap(button);
      await tester.pump();
      expect(ticks, findsNothing);
      expect(find.text('trieu.ngo'), findsNothing);
      expect(find.text('tuan.phan'), findsOneWidget);
      expect(find.text('Chưa có PIC'), findsOneWidget);
      await tester.tap(button);
      await tester.pump();
      expect(ticks, findsNWidgets(2));
    });
  }
}
