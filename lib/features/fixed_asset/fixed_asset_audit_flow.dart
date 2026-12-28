import 'package:flutter/foundation.dart' show ValueListenable;

import 'package:chuphinh/core/models/fixed_asset_audit_save_response.dart';
import 'package:chuphinh/core/models/fixed_asset_reprint_info.dart';
import 'package:chuphinh/features/fixed_asset/fixed_asset_location.dart';
import 'package:chuphinh/features/fixed_asset/fixed_asset_qr_parser.dart';

// Quy tắc nghiệp vụ thuần (không state, không UI) của luồng kiểm kê:
// chọn location bằng cascade (đủ 4 ô) -> QR -> audit-check -> save
// (backend vẫn có thể yêu cầu xác nhận sai vị trí).

/// saved (insert mới) và alreadyAudited (đã có trong kỳ) là hai kết quả
/// nghiệp vụ khác nhau, không gộp chung.
enum FixedAssetScanStatus {
  idle,
  checking,
  saving,
  saved,
  alreadyAudited,

  /// Sai vị trí so với MASTER: đang chờ xác nhận hoặc operator đã Hủy.
  locationMismatch,

  /// Đã lưu sau khi operator xác nhận "Vẫn lưu".
  mismatchSaved,
  unknownSaved,
  failed,

  /// MANUAL: vị trí in trên QR khác vị trí đang chọn: đang chờ xác nhận
  /// hoặc operator đã "Bỏ qua".
  qrLocationMismatch,

  /// Đã lưu với QR lệch vị trí: đã kiểm kê, cần in lại QR
  /// (backend không đếm vào tiến độ).
  qrReprintSaved,

  /// Máy đang chờ in lại được quét bằng tem cũ: không đổi gì, vẫn cần in tem
  /// (không hiện "Đã kiểm kê").
  qrLabelNotReplaced,

  /// Tem mới khớp vị trí thực tế: backend đã gỡ đánh dấu in lại.
  qrReprintCleared,

  /// Máy đang chờ thay QR, quét ở màn này (backend trả pendingQrReplace):
  /// không gỡ cờ, thay QR ở tab "3) Thay QR".
  qrReplacePending,

  /// Máy đã thay QR (reprintSts): đã kiểm kê, card xanh + giờ thay QR.
  qrReplaced,
}

/// Dropdown của cascade MANUAL (đánh dấu ô còn trống đầu tiên).
enum FixedAssetManualField { fac, floor, positionA, positionAA }

/// Dữ liệu cho dialog xác nhận sai vị trí (UI tự quyết cách hiển thị).
///
/// - [actual] có: mapped mismatch.
/// - [actual] null + [unmappedActual] có: vị trí đang quét không có trong MAP.
class FixedAssetMismatchPrompt {
  final String machineCode;
  final String faName;
  final FixedAssetAuditLocation? master;
  final FixedAssetAuditLocation? actual;
  final FixedAssetUnmappedActual? unmappedActual;

  /// MASTER looked up while the dialog is already open (MANUAL local
  /// check); overrides [master] once it has a value.
  final ValueListenable<FixedAssetAuditLocation?>? masterUpdates;

  /// MANUAL flow: large "Vẫn lưu" / "Bỏ qua" buttons.
  final bool manual;

  const FixedAssetMismatchPrompt({
    required this.machineCode,
    required this.faName,
    required this.master,
    required this.actual,
    this.unmappedActual,
    this.masterUpdates,
    this.manual = false,
  });
}

/// UI trả true = "Vẫn lưu", false = "Hủy".
typedef FixedAssetConfirmMismatch =
    Future<bool> Function(FixedAssetMismatchPrompt prompt);

/// Vị trí in trên QR, gửi kèm mọi POST /audit của scan (qrFloor /
/// qrPositionA / qrPositionAA / qrLocationMismatch).
/// Field null = QR không có thông tin đó (layout KVH_{mã máy}_{floor}_{AA}
/// không in PositionA: backend tự tra A_Qr từ MAP).
class FixedAssetQrLocationCheck {
  final String? floor;
  final String? positionA;
  final String? positionAA;
  final bool mismatch;

  const FixedAssetQrLocationCheck({
    this.floor,
    this.positionA,
    this.positionAA,
    required this.mismatch,
  });
}

/// So vị trí dropdown với các field vị trí QR có (bỏ mọi khoảng trắng, không
/// phân biệt hoa thường). Field QR rỗng -> bỏ qua; QR không có vị trí ->
/// không lệch. Fac không so (QR không in Fac, chưa có bảng alias).
FixedAssetQrLocationCheck fixedAssetManualQrCheck(
  FixedAssetQrData qr,
  FixedAssetAuditLocation selected,
) {
  String norm(String v) => v.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  String? valueOf(String v) => v.trim().isEmpty ? null : v.trim();
  bool differs(String? qrValue, String selectedValue) =>
      qrValue != null && norm(qrValue) != norm(selectedValue);

  final floor = valueOf(qr.floor);
  final positionA = valueOf(qr.positionA);
  final positionAA = valueOf(qr.positionAA);
  final mismatch =
      differs(floor, selected.floor) ||
      differs(positionA, selected.positionA) ||
      differs(positionAA, selected.positionAA);

  return FixedAssetQrLocationCheck(
    floor: floor,
    positionA: positionA,
    positionAA: positionAA,
    mismatch: mismatch,
  );
}

/// Dữ liệu cho dialog "QR không khớp vị trí đang chọn" (MANUAL).
class FixedAssetQrMismatchPrompt {
  final String machineCode;
  final String faName;
  final FixedAssetAuditLocation selected;
  final FixedAssetQrLocationCheck qr;

  const FixedAssetQrMismatchPrompt({
    required this.machineCode,
    required this.faName,
    required this.selected,
    required this.qr,
  });
}

/// UI trả true = "Vẫn lưu (đánh dấu in lại QR)", false = "Bỏ qua".
typedef FixedAssetConfirmQrMismatch =
    Future<bool> Function(FixedAssetQrMismatchPrompt prompt);

/// Máy đang chờ in lại tem, vị trí tem / vị trí chọn khác vị trí thực tế đã
/// ghi nhận: hỏi "máy đã dời?" (labels dạng "Fac/Floor/A/AA").
class FixedAssetReprintMovePrompt {
  final String machineCode;
  final String faName;

  /// Vị trí thực tế đang ghi nhận (reprintAct*); null = không tra được.
  final String? recordedLabel;
  final String selectedLabel;

  const FixedAssetReprintMovePrompt({
    required this.machineCode,
    required this.faName,
    required this.recordedLabel,
    required this.selectedLabel,
  });
}

/// UI trả true = "Xác nhận đã dời", false = "Hủy".
typedef FixedAssetConfirmReprintMove =
    Future<bool> Function(FixedAssetReprintMovePrompt prompt);

/// Quét lại máy needsQrReprint (theo audit-check, trước mọi dialog / save).
enum FixedAssetReprintRescan {
  /// QR = reprintQr*: card "QR chưa được thay", không save.
  oldLabel,

  /// Save (kèm qr*), backend quyết định: QR = reprintAct* và vị trí chọn =
  /// reprintAct* (gỡ cờ), hoặc dòng NO_QR / không rõ tem hiện tại.
  save,

  /// Còn lại: dialog "Máy đã dời?", xác nhận thì save với
  /// confirmLocationMismatch.
  moved,
}

/// [selectedFac]... = vị trí đang chọn (dropdown). Cùng quy tắc với backend: Fac chỉ so khi cả hai có. QR
/// không in A thì không so A (backend tự tra; lệch thì POST trả
/// requiresConfirmation -> dialog dời).
///
/// Dòng NO_QR (reprintQr* null) hoặc không có reprint*: không có "QR cũ" để
/// so -> luôn save, backend gỡ cờ hoặc yêu cầu xác nhận dời.
FixedAssetReprintRescan classifyFixedAssetReprintRescan(
  FixedAssetQrData qr,
  FixedAssetReprintInfo? reprint, {
  required String? selectedFac,
  required String selectedFloor,
  required String? selectedPositionA,
  required String selectedPositionAA,
}) {
  if (reprint == null || reprint.labelUnknown || !reprint.hasLabel) {
    return FixedAssetReprintRescan.save;
  }
  final isOldLabel = fixedAssetQrIsOldLabel(qr, reprint);
  if (!reprint.hasAct) {
    return isOldLabel
        ? FixedAssetReprintRescan.oldLabel
        : FixedAssetReprintRescan.moved;
  }

  String norm(String? v) => (v ?? '').trim().toUpperCase();
  bool same(String? a, String? b) =>
      norm(a).isNotEmpty && norm(a) == norm(b);
  bool sameIfBoth(String? a, String? b) =>
      norm(a).isEmpty || norm(b).isEmpty || norm(a) == norm(b);

  final qrIsActual =
      same(qr.floor, reprint.actFloor) &&
      same(qr.positionAA, reprint.actPositionAA) &&
      sameIfBoth(qr.positionA, reprint.actPositionA);
  final selectedIsActual =
      sameIfBoth(selectedFac, reprint.actFac) &&
      same(selectedFloor, reprint.actFloor) &&
      same(selectedPositionA, reprint.actPositionA) &&
      same(selectedPositionAA, reprint.actPositionAA);

  // Đúng vị trí thực tế xét trước "tem cũ" (cùng thứ tự với backend).
  if (qrIsActual && selectedIsActual) return FixedAssetReprintRescan.save;
  return isOldLabel
      ? FixedAssetReprintRescan.oldLabel
      : FixedAssetReprintRescan.moved;
}

/// QR vừa quét vẫn là tem cũ ([label].qr*), cùng quy tắc với backend: Floor
/// + AA phải trùng; A chỉ so khi cả hai có. Tem cũ không rõ / NO_QR -> false.
bool fixedAssetQrIsOldLabel(FixedAssetQrData qr, FixedAssetReprintInfo? label) {
  if (label == null || label.labelUnknown || !label.hasLabel) return false;
  String norm(String? v) =>
      (v ?? '').replaceAll(RegExp(r'\s+'), '').toUpperCase();
  bool same(String qrValue, String? labelValue) =>
      norm(qrValue) == norm(labelValue);

  if (qr.floor.trim().isEmpty || qr.positionAA.trim().isEmpty) return false;
  if (!same(qr.floor, label.qrFloor)) return false;
  if (!same(qr.positionAA, label.qrPositionAA)) return false;
  final labelA = label.qrPositionA;
  if (qr.positionA.trim().isNotEmpty &&
      labelA != null &&
      labelA.trim().isNotEmpty &&
      !same(qr.positionA, labelA)) {
    return false;
  }
  return true;
}

/// Insert mới cho machine MASTER (kể cả mismatch đã xác nhận) -> tiến độ đổi.
bool isNewFixedAssetMasterAudit(FixedAssetAuditSaveResponse? result) {
  return result != null &&
      result.saved &&
      !result.alreadyAudited &&
      !result.unknownMachine;
}

/// Backend yêu cầu xác nhận sai vị trí khi POST, hoặc máy
/// đang chờ in lại tem có vị trí khác vị trí thực tế đã ghi nhận
/// ([fixedAssetSaveIsReprintMove], response có alreadyAudited = true).
bool fixedAssetSaveNeedsConfirmation(
  FixedAssetAuditSaveResponse? result, {
  required bool confirmLocationMismatch,
}) {
  // pendingQrReplace: chỉ báo "chờ thay QR", không hỏi gì.
  return result != null &&
      !confirmLocationMismatch &&
      !result.pendingQrReplace &&
      !result.saved &&
      result.requiresConfirmation &&
      (!result.alreadyAudited || result.needsQrReprint);
}

/// requiresConfirmation của nhánh quét lại máy đang chờ in lại tem.
bool fixedAssetSaveIsReprintMove(FixedAssetAuditSaveResponse result) =>
    result.alreadyAudited && result.needsQrReprint;

/// Lỗi 400 khi máy chờ in lại mà request thiếu qrFloor / qrPositionAA.
bool fixedAssetIsMissingQrLocationError(String message) {
  final lower = message.toLowerCase();
  return lower.contains('qrfloor') && lower.contains('required');
}

/// Lỗi 400 "không có trong danh sách" (máy không thuộc danh sách kiểm kê):
/// báo trên camera, không lưu, quét lại được.
bool fixedAssetIsNotInListError(String message) =>
    message.toLowerCase().contains('không có trong danh sách');

String fixedAssetErrorText(Object error) {
  return error.toString().replaceFirst('Exception: ', '');
}
