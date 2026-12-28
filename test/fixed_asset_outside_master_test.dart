import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chuphinh/core/api/fixed_asset_backend.dart';
import 'package:chuphinh/core/models/fixed_asset_qr_mismatch.dart';
import 'package:chuphinh/features/fixed_asset/replace/fixed_asset_replace_controller.dart';
import 'package:chuphinh/features/fixed_asset/replace/fixed_asset_replace_models.dart';
import 'package:chuphinh/features/fixed_asset/replace/fixed_asset_replace_strings.dart';
import 'package:chuphinh/features/fixed_asset/replace/widgets/fixed_asset_outside_master_bar.dart';
import 'package:chuphinh/features/fixed_asset/replace/widgets/fixed_asset_replace_task_tile.dart';

FixedAssetQrMismatch _row(String code, String fac, {bool? inMaster}) =>
    FixedAssetQrMismatch.fromJson({
      'machineCode': code,
      'facAct': fac,
      'floorAct': '1F',
      'positionAAct': 'A6',
      'positionAAAct': 'A6-3',
      'auditMode': 'NO_QR',
      if (inMaster != null) 'inMaster': inMaster,
    });

class _FakeBackend extends FixedAssetBackend {
  List<FixedAssetQrMismatch> rows = [
    _row('A-044', 'Fac_A', inMaster: false),
    _row('A-100', 'Fac_A', inMaster: true),
    _row('A-166', 'Fac_C', inMaster: false),
  ];

  @override
  Future<List<FixedAssetQrMismatch>> fetchQrMismatch({String? fac}) async =>
      rows;
}

void main() {
  test('API cũ chưa trả inMaster: không báo nhầm ngoài danh sách', () {
    expect(_row('A-1', 'Fac_A').inMaster, isTrue);
    expect(_row('A-1', 'Fac_A', inMaster: false).inMaster, isFalse);
  });

  test('đếm máy ngoài danh sách theo xưởng và theo khu', () async {
    final c = FixedAssetReplaceController(api: _FakeBackend());
    addTearDown(c.dispose);
    await c.load();
    expect((c.visibleCount, c.outsideMasterCount), (3, 2));
    c.setFac('Fac_A');
    expect((c.visibleCount, c.outsideMasterCount), (2, 1));
    expect(c.floors.single.areas.single.zones.single.outsideMasterCount, 1);
  });

  test('chỉ xem máy ngoài danh sách, hết máy thì tự bỏ lọc', () async {
    final api = _FakeBackend();
    final c = FixedAssetReplaceController(api: api);
    addTearDown(c.dispose);
    List<String> codes() => [
      for (final f in c.floors)
        for (final a in f.areas)
          for (final z in a.zones)
            for (final t in c.zoneByKey(z.key, z).tasks) t.machineCode,
    ];
    await c.load();
    expect(codes(), ['A-044', 'A-100', 'A-166']);

    c.toggleOnlyOutsideMaster();
    expect(codes(), ['A-044', 'A-166']);
    expect((c.visibleCount, c.outsideMasterCount), (3, 2));

    c.toggleOnlyOutsideMaster();
    expect(codes(), ['A-044', 'A-100', 'A-166']);

    c.toggleOnlyOutsideMaster();
    api.rows = [_row('A-100', 'Fac_A', inMaster: true)];
    await c.load(silent: true);
    expect(c.onlyOutsideMaster, isFalse);
    expect(codes(), ['A-100']);
  });

  testWidgets('thanh lọc bấm được, không tràn ở màn hẹp', (tester) async {
    var taps = 0;
    for (final active in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 296,
                child: FixedAssetOutsideMasterBar(
                  count: 4,
                  active: active,
                  onTap: () => taps++,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(FixedAssetOutsideMasterBar));
    }
    expect(taps, 2);
  });

  testWidgets('thẻ máy chỉ hiện nhãn khi ngoài danh sách', (tester) async {
    Future<void> pump(bool inMaster) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: FixedAssetReplaceTaskTile(
              task: FixedAssetReplaceTask(
                _row('A-044', 'Fac_A', inMaster: inMaster),
              ),
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    await pump(false);
    expect(find.text(FixedAssetReplaceStrings.outsideMaster), findsOneWidget);
    await pump(true);
    expect(find.text(FixedAssetReplaceStrings.outsideMaster), findsNothing);
  });
}
