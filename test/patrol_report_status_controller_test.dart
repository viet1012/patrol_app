// Controller kéo theo dart:html nên chỉ chạy trên trình duyệt:
//   flutter test --platform chrome test/patrol_report_status_controller_test.dart
@TestOn('browser')
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chuphinh/core/models/auth_me.dart';
import 'package:chuphinh/core/network/dio_client.dart';
import 'package:chuphinh/features/patrol/summary/core/patrol_report_case_status.dart';
import 'package:chuphinh/features/patrol/summary/core/patrol_report_table_controller.dart';
import 'package:chuphinh/features/patrol/summary/core/patrol_report_table_query.dart';
import 'package:chuphinh/features/patrol/summary/core/patrol_report_table_url.dart';

/// Trả danh sách case cố định cho mọi request.
class _FakeAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final now = DateTime.now().toIso8601String();
    final statuses = ['Doing', null, 'Redo', 'Pro_Done', 'Closed', 'CLOSED '];
    return ResponseBody.fromString(
      jsonEncode([
        for (final (i, status) in statuses.indexed)
          {
            'id': i + 1,
            'stt': i + 1,
            'grp': i.isEven ? 'Group 10' : 'Group 11',
            'plant': 'Fac_2',
            'createdAt': now,
            'at_status': status,
          },
      ]),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

PatrolReportTableController _controller([
  Map<String, List<String>> params = const {},
]) => PatrolReportTableController(
  patrolGroup: 'Patrol',
  plant: 'Fac_2',
  accountCode: '1',
  auth: AuthMe(empId: '1', role: '', permissions: const {}),
  initialState: PatrolReportTableUrl.decode(
    params,
    defaults: PatrolReportTableController.defaultViewState(),
    columns: PatrolReportTableController(
      patrolGroup: '',
      plant: '',
      accountCode: '',
      auth: AuthMe(empId: '', role: '', permissions: const {}),
    ).columns,
    pageSizeOptions: PatrolReportTableController.pageSizeOptions,
  ),
);

void main() {
  const open = PatrolReportCaseStatus.open;
  const waitHse = PatrolReportCaseStatus.waitHse;
  const closed = PatrolReportCaseStatus.closed;

  setUp(() => DioClient.dio.httpClientAdapter = _FakeAdapter());

  test('mặc định 100 dòng mỗi trang', () {
    expect(PatrolReportTableController.defaultViewState().rowsPerPage, 100);
  });

  test('lọc theo nhóm trạng thái, số đếm không đổi theo nút đang chọn', () async {
    final c = _controller();
    addTearDown(c.dispose);
    await c.reload();
    expect(c.loadError, isNull);
    final all = {open: 3, waitHse: 1, closed: 2};
    List<int> ids() => [for (final r in c.filteredReports) r.id!]..sort();
    expect(c.statusCounts, all);
    expect(ids(), [1, 2, 3, 4, 5, 6]);

    c.toggleStatus(open);
    expect(ids(), [1, 2, 3]); // gồm case trống trạng thái
    expect(c.statusCounts, all);
    c.toggleStatus(closed);
    expect(c.selectedStatus, closed);
    expect(ids(), [5, 6]); // không phân biệt hoa thường
    c.toggleStatus(waitHse);
    expect(ids(), [4]);

    // Kết hợp với lọc Group.
    c.selectGroup('Group 10');
    expect(c.statusCounts, {open: 2, waitHse: 0, closed: 1});

    expect(c.hasStatusFilter, isTrue);
    c.clearStatus();
    expect(c.hasStatusFilter, isFalse);
    expect(c.selectedStatus, isNull);
    expect(ids(), [1, 3, 5]);
  });

  test('giữ nút đang chọn sau khi F5, Excel theo cùng bộ lọc', () async {
    final c = _controller();
    addTearDown(c.dispose);
    await c.reload();
    c.toggleStatus(open);
    final uri = PatrolReportTableUrl.encode(
      group: 'Patrol',
      plant: 'Fac_2',
      state: c.viewState,
      defaults: PatrolReportTableController.defaultViewState(),
      searchText: '',
    );
    final restored = _controller(uri.queryParametersAll);
    addTearDown(restored.dispose);
    await restored.reload();
    expect(restored.selectedStatus, open);
    expect(restored.filteredReports.length, 3);

    final export = PatrolReportTableQuery.buildExportQuery(
      filterValues: c.viewState.filterValues,
      columns: c.columns,
      fromDate: c.viewState.fromDate,
      toDate: c.viewState.toDate,
      patrolGroup: 'Patrol',
      plant: 'Fac_2',
    );
    expect(export.afStatus!.split(','), unorderedEquals(['Doing', 'Redo']));
  });
}
