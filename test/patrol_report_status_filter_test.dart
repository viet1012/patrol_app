import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chuphinh/features/patrol/summary/core/patrol_report_case_status.dart';
import 'package:chuphinh/features/patrol/summary/widgets/shared/patrol_report_pagination.dart';
import 'package:chuphinh/features/patrol/summary/widgets/shared/patrol_report_status_filter.dart';
import 'package:chuphinh/features/patrol/summary/widgets/shared/patrol_report_table_toolbar.dart';

void main() {
  // Font thật để đo bề rộng (font mặc định của test rộng gần gấp đôi).
  setUpAll(() async {
    final bytes = File(
      'assets/fonts/Roboto/Roboto-VariableFont_wdth.ttf',
    ).readAsBytesSync();
    await (FontLoader('Roboto')
          ..addFont(Future.value(ByteData.sublistView(bytes))))
        .load();
  });

  const open = PatrolReportCaseStatus.open;
  const waitHse = PatrolReportCaseStatus.waitHse;
  const closed = PatrolReportCaseStatus.closed;

  test('gom at_status thành 3 nhóm', () {
    for (final (raw, group) in [
      ('Doing', open),
      ('Redo', open),
      (null, open),
      ('Pro_Done', waitHse),
      ('Closed', closed),
      (' CLOSED ', closed),
    ]) {
      expect(PatrolReportCaseStatus.of(raw), group, reason: '$raw');
    }
  });

  for (final (width, compact) in [
    (1900.0, false),
    (1500.0, false),
    (1499.0, false),
    (700.0, false),
    (340.0, true),
  ]) {
    testWidgets('thanh công cụ rộng $width: đủ 3 nút, không tràn', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final search = TextEditingController();
      addTearDown(search.dispose);
      PatrolReportCaseStatus? tapped;
      int? page;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            fontFamily: 'Roboto',
            platform: compact
                ? TargetPlatform.android
                : TargetPlatform.windows,
          ),
          home: Scaffold(
            body: Column(
              children: [
                PatrolReportTableToolbar(
                  searchController: search,
                  canClear: false,
                  downloading: false,
                  onBack: () {},
                  onReload: () {},
                  onDownload: () {},
                  onClear: () {},
                  onColumns: () {},
                  compact: compact,
                  pagination: compact
                      ? null
                      : PatrolReportPagination(
                          page: 1,
                          rowsPerPage: 100,
                          totalItems: 1078,
                          totalPages: 11,
                          pageSizeOptions: const [30, 100],
                          onPageChanged: (p) => page = p,
                          onRowsPerPageChanged: (_) {},
                        ),
                  statusFilter: PatrolReportStatusFilter(
                    counts: const {open: 1000, waitHse: 1000, closed: 1000},
                    selected: open,
                    allSelected: false,
                    grandTotal: 9000,
                    onTap: (s) => tapped = s,
                    onTapAll: () => tapped = null,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      for (final s in PatrolReportCaseStatus.values) {
        final button = find.text('${s.label} (1000)');
        await tester.ensureVisible(button);
        await tester.tap(button);
        expect(tapped, s);
      }
      final all = find.text('Total (3000)');
      await tester.ensureVisible(all);
      await tester.tap(all);
      expect(tapped, isNull);
      expect(
        tester.getSize(find.byType(TextField)).width,
        greaterThan(compact ? 80 : 200),
      );
      if (!compact) {
        // Phân trang nằm trong toolbar; đủ rộng thì cả thanh chỉ 1 hàng.
        await tester.tap(find.byIcon(Icons.chevron_right));
        expect(page, 2);
        expect(find.text('101–200 of 1078'), findsOneWidget);
        final height = tester
            .getSize(find.byType(PatrolReportTableToolbar))
            .height;
        expect(height, lessThanOrEqualTo(width >= 1500 ? 44 : 84));
      }
    });
  }
}
