import 'package:chuphinh/core/models/patrol_report_model.dart';
import 'package:chuphinh/features/patrol/recheck/layout/recheck_pic_filter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PatrolReportModel report({String? pic, String? assign}) =>
    PatrolReportModel.fromJson({'pic': pic, 'at_assign': assign});

String? picOf({String? pic, String? assign}) =>
    report(pic: pic, assign: assign).responsiblePic;

void main() {
  test('at_assign trước, không có thì pic gốc (như bảng PIC của BE)', () {
    expect(picOf(pic: 'Mr A', assign: 'Mr B'), 'Mr B');
    expect(picOf(pic: ' Mr A ', assign: '  '), 'Mr A');
    expect(picOf(pic: 'Mr A'), 'Mr A');
    expect(picOf(pic: ' '), isNull);
  });

  test('đếm lỗi theo PIC: nhiều nhất trước, chưa có PIC ở cuối', () {
    final reports = [
      report(),
      report(),
      report(),
      report(pic: 'Mr B'),
      report(pic: 'Mr C', assign: 'Mr A'),
      report(pic: 'Mr A'),
    ];
    expect(countByPic(reports), [('Mr A', 2), ('Mr B', 1), (kNoPic, 3)]);
  });

  testWidgets('bấm chọn PIC, bấm lại hoặc "Tất cả PIC" = bỏ lọc', (t) async {
    String? selected;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) => RecheckPicFilterBar(
              pics: const [('Mr A', 2), (kNoPic, 1)],
              selected: selected,
              onChanged: (v) => setState(() => selected = v),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String text) async {
      await t.tap(find.textContaining(text));
      await t.pumpAndSettle();
    }

    expect(find.textContaining('3 lỗi'), findsOneWidget);
    await tap('Mr A');
    expect(selected, 'Mr A');
    await tap('Mr A');
    expect(selected, isNull);
    await tap('Chưa có PIC');
    expect(selected, kNoPic);
    await tap('Tất cả PIC');
    expect(selected, isNull);
  });
}
