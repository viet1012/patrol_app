import 'package:flutter_test/flutter_test.dart';

import 'package:chuphinh/core/models/fixed_asset_summary.dart';

void main() {
  test('chờ thay QR: đủ vị trí, người kiểm, vị trí trên QR', () {
    final m = FixedAssetPendingMachine.fromJson({
      'pic': 'a.b@x.com',
      'picName': 'a.b',
      'machineCode': 'M1',
      'machineName': 'Lathe',
      'fac': 'Fac A',
      'floor': '1F',
      'a': 'A1',
      'aa': 'A1-2',
      'otherLocations': null,
      'audited': true,
      'auditUserName': '1_Name',
      'auditedAt': '2026-12-01T08:30:00',
      'qrLocation': 'Fac A/1F/A2/A2-1',
    });

    expect(m.audited, isTrue);
    expect(m.locationLabel, 'Fac A/1F/A1/A1-2');
    expect(m.auditedAt, DateTime(2026, 12, 1, 8, 30));
    expect(m.matches(''), isTrue);
    expect(m.matches('lathe'), isTrue);
    expect(m.matches('a2-1'), isTrue);
    expect(m.matches('khong-co'), isFalse);
  });

  test('chưa kiểm, chưa có PIC, vị trí chưa map Fac, nhiều vị trí', () {
    final m = FixedAssetPendingMachine.fromJson({
      'pic': null,
      'picName': 'Chưa có PIC',
      'machineCode': 'M2',
      'fac': null,
      'floor': '2F',
      'a': 'B1',
      'aa': 'B1-1',
      'otherLocations': 'Fac A/1F/A1/A1-1',
      'audited': false,
    });

    expect(m.pic, isEmpty);
    expect(m.picName, 'Chưa có PIC');
    expect(m.audited, isFalse);
    expect(m.auditedAt, isNull);
    expect(m.locationLabel, '2F/B1/B1-1; Fac A/1F/A1/A1-1');
  });
}
