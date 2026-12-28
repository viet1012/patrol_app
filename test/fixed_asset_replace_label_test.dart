import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:chuphinh/core/api/fixed_asset_backend.dart';
import 'package:chuphinh/core/models/fixed_asset_audit_save_response.dart';
import 'package:chuphinh/core/models/fixed_asset_qr_mismatch.dart';
import 'package:chuphinh/core/models/fixed_asset_reprint_info.dart';
import 'package:chuphinh/features/fixed_asset/fixed_asset_audit_flow.dart';
import 'package:chuphinh/features/fixed_asset/fixed_asset_qr_parser.dart';
import 'package:chuphinh/features/fixed_asset/replace/fixed_asset_replace_controller.dart';
import 'package:chuphinh/features/fixed_asset/replace/fixed_asset_replace_models.dart';

/// Backend gỡ cờ mọi tem được gửi lên; đếm số lần POST.
class _FakeBackend extends FixedAssetBackend {
  int saves = 0;

  @override
  Future<FixedAssetAuditSaveResponse> saveAudit({
    required String? fac,
    required String floor,
    required String? positionA,
    required String positionAA,
    required String machineCode,
    required String userId,
    required String userName,
    String note = '',
    bool confirmLocationMismatch = false,
    String? mode,
    String? qrFloor,
    String? qrPositionA,
    String? qrPositionAA,
    bool? qrLocationMismatch,
    bool? needsQrReprint,
    bool? qrReplace,
    String? pic,
    Uint8List? photo,
    String? qrRaw,
  }) async {
    saves++;
    return FixedAssetAuditSaveResponse.fromJson({
      'success': true,
      'alreadyAudited': true,
      'reprintSts': true,
      'machineCode': machineCode,
    });
  }
}

FixedAssetReplaceTask _task({required String act, required String qr}) =>
    FixedAssetReplaceTask(
      FixedAssetQrMismatch(
        machineCode: 'A-1730',
        faName: 'Machine',
        facAct: 'Fac_A',
        floorAct: '1F',
        positionA: act.split('-').first,
        positionAA: act,
        facQr: 'Fac_A',
        qrFloor: '1F',
        qrPositionA: qr.split('-').first,
        qrPositionAA: qr,
        auditMode: 'MANUAL',
        userName: 'Name',
      ),
    );

String _label(String aa) => 'KVH_A-1730_1F_${aa}_Machine';

void main() {
  group('Thay QR: quét tem mới', () {
    late _FakeBackend api;
    late FixedAssetReplaceController controller;

    setUp(() {
      api = _FakeBackend();
      controller = FixedAssetReplaceController(api: api);
    });
    tearDown(() => controller.dispose());

    Future<FixedAssetReplaceScanOutcome> scan(
      FixedAssetReplaceTask task,
      String aa,
    ) => controller.scanNewQr(task, _label(aa), userId: '1', userName: 'Name');

    test('tem đúng vị trí thực tế được nhận dù trùng tem cũ', () async {
      final task = _task(act: 'A3-1', qr: 'A3-1');
      final outcome = await scan(task, 'A3-1');
      expect(outcome.error, isNull);
      expect(api.saves, 1);
      expect(controller.isDone(task), isTrue);
    });

    test('tem cũ sai vị trí vẫn bị chặn, không gửi backend', () async {
      final outcome = await scan(_task(act: 'A6-1', qr: 'A3-1'), 'A3-1');
      expect(outcome.error, isNotNull);
      expect(api.saves, 0);
    });
  });

  group('Kiểm kê: phân loại quét lại máy chờ in tem', () {
    FixedAssetReprintRescan classify(String act, String old, String scanned) =>
        classifyFixedAssetReprintRescan(
          parseFixedAssetQr(_label(scanned)),
          FixedAssetReprintInfo(
            actFac: 'Fac_A',
            actFloor: '1F',
            actPositionA: act.split('-').first,
            actPositionAA: act,
            qrFac: 'Fac_A',
            qrFloor: '1F',
            qrPositionA: old.split('-').first,
            qrPositionAA: old,
          ),
          selectedFac: 'Fac_A',
          selectedFloor: '1F',
          selectedPositionA: act.split('-').first,
          selectedPositionAA: act,
        );

    test('đúng vị trí xét trước tem cũ', () {
      expect(classify('A3-1', 'A3-1', 'A3-1'), FixedAssetReprintRescan.save);
      expect(classify('A6-1', 'A3-1', 'A6-1'), FixedAssetReprintRescan.save);
      expect(
        classify('A6-1', 'A3-1', 'A3-1'),
        FixedAssetReprintRescan.oldLabel,
      );
      expect(classify('A6-1', 'A3-1', 'A9-1'), FixedAssetReprintRescan.moved);
    });
  });
}
