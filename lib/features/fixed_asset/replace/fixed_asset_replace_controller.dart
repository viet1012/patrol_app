import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:chuphinh/core/api/fixed_asset_api.dart' show FixedAssetApi;
import 'package:chuphinh/core/api/fixed_asset_backend.dart';
import 'package:chuphinh/core/models/fixed_asset_audit_save_response.dart';
import 'package:chuphinh/features/fixed_asset/fixed_asset_audit_flow.dart'
    show
        fixedAssetErrorText,
        fixedAssetIsNotInListError,
        fixedAssetManualQrCheck;
import 'package:chuphinh/features/fixed_asset/fixed_asset_location.dart';
import 'package:chuphinh/features/fixed_asset/fixed_asset_pic_filter.dart';
import 'package:chuphinh/features/fixed_asset/fixed_asset_qr_parser.dart';
import 'package:chuphinh/features/fixed_asset/replace/fixed_asset_replace_models.dart';
import 'package:chuphinh/features/fixed_asset/replace/fixed_asset_replace_strings.dart';

/// Lỗi một lần quét ở bước thay QR. [apiFailed] false: QR sai, camera vẫn
/// mở để quét tiếp; true: POST lỗi / backend chưa gỡ cờ, đóng camera và báo
/// ở màn "Việc cần làm".
class FixedAssetReplaceScanError {
  final String message;
  final bool apiFailed;

  const FixedAssetReplaceScanError(this.message, {this.apiFailed = false});
}

/// Kết quả một lần quét: [error] null = đúng. Bước QR mới thành công:
/// [photoUrl] = ảnh đã lưu (photoSaved); [photoFailed] = chụp / lưu ảnh lỗi.
class FixedAssetReplaceScanOutcome {
  final FixedAssetReplaceScanError? error;
  final String? photoUrl;
  final bool photoFailed;

  const FixedAssetReplaceScanOutcome([this.error])
    : photoUrl = null,
      photoFailed = false;

  const FixedAssetReplaceScanOutcome.photo(String this.photoUrl)
    : error = null,
      photoFailed = false;

  const FixedAssetReplaceScanOutcome.photoFailed()
    : error = null,
      photoUrl = null,
      photoFailed = true;
}

/// Ảnh bước QR cũ đã chụp nhưng chưa có auditId; [done] = kết quả upload.
class _PendingBeforePhoto {
  final Uint8List bytes;
  final String userId;
  final String qr;
  final Completer<bool> done = Completer<bool>();

  _PendingBeforePhoto(this.bytes, this.userId, this.qr);
}

/// Nhóm theo PositionA thực tế: các khu AA bên trong.
class FixedAssetReplaceArea {
  final String positionA;
  final List<FixedAssetReplaceZone> zones;

  const FixedAssetReplaceArea(this.positionA, this.zones);

  int get count => zones.fold(0, (sum, z) => sum + z.tasks.length);
}

/// Nhóm theo (Fac, Floor) thực tế.
class FixedAssetReplaceFloor {
  final String fac;
  final String floor;
  final List<FixedAssetReplaceArea> areas;

  const FixedAssetReplaceFloor(this.fac, this.floor, this.areas);

  int get count => areas.fold(0, (sum, a) => sum + a.count);
}

/// State màn "Thay QR": máy còn chờ thay QR (GET /qr-mismatch, mọi xưởng),
/// lọc PIC + xưởng, gom Floor → A → AA theo vị trí thực tế (*_Act).
class FixedAssetReplaceController extends ChangeNotifier {
  FixedAssetReplaceController({this.api = const FixedAssetBackend()}) {
    // PIC rút từ chính danh sách chờ (không gọi GET /pics).
    picFilter = FixedAssetPicFilter(api: api, localOnly: true)
      ..addListener(_onPicChanged);
  }

  final FixedAssetBackend api;

  /// PIC (chung các màn trong phiên); lọc phía FE theo pic của dòng.
  late final FixedAssetPicFilter picFilter;

  bool _disposed = false;
  int _req = 0;

  bool _loading = true;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  List<FixedAssetReplaceTask> _tasks = const <FixedAssetReplaceTask>[];
  List<FixedAssetReplaceTask> get tasks => _tasks;

  /// Xưởng đang lọc; null = tất cả.
  String? _fac;
  String? get fac => _fac;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final pending in _pendingBefore.values) {
      if (!pending.done.isCompleted) pending.done.complete(true);
    }
    _pendingBefore.clear();
    picFilter.dispose();
    super.dispose();
  }

  /// PIC đổi (ở màn này hoặc màn khác) / danh sách PIC tải xong.
  void _onPicChanged() {
    if (_fac != null && !facs.contains(_fac)) _fac = null;
    _notify();
  }

  /// Máy của PIC đang chọn (máy không có PIC chỉ có ở "Tất cả PIC").
  Iterable<FixedAssetReplaceTask> get _picTasks =>
      _tasks.where((t) => picFilter.matches(t.row.pic));

  /// [silent]: tải lại khi quay về từ màn quét, giữ danh sách cũ tới khi có
  /// kết quả (lỗi thì giữ nguyên).
  Future<void> load({bool silent = false}) async {
    final req = ++_req;
    if (!silent) {
      _loading = true;
      _error = null;
      _notify();
    }

    try {
      final rows = await api.fetchQrMismatch();
      if (_disposed || req != _req) return;
      _tasks = rows
          .where((r) => r.machineCode.isNotEmpty)
          .map(FixedAssetReplaceTask.new)
          .toList(growable: false);
      // Tính lại danh sách PIC + số máy chờ.
      picFilter.setFromRows(_tasks.map((t) => t.row));
      _flushPendingBefore();
      _error = null;
      _loading = false;
      if (_fac != null && !facs.contains(_fac)) _fac = null;
      _notify();
    } catch (error) {
      if (_disposed || req != _req) return;
      _loading = false;
      if (!silent) _error = fixedAssetErrorText(error);
      _notify();
    }
  }

  void setFac(String? value) {
    if (value == _fac) return;
    _fac = value;
    _notify();
  }

  /// Xưởng (thực tế) có trong dữ liệu, sắp theo tên.
  List<String> get facs {
    final set = <String>{
      for (final t in _picTasks)
        if ((t.row.facAct ?? '').isNotEmpty) t.row.facAct!,
    };
    return set.toList()..sort();
  }

  bool _inFac(String? fac) => _fac == null || (fac ?? '') == _fac;

  /// Máy của xưởng đang lọc (kể cả chưa rõ vị trí).
  Iterable<FixedAssetReplaceTask> get _visibleTasks => _picTasks.where(
    (t) => _inFac(t.row.facAct) || t.row.facAct == null,
  );

  int get visibleCount => _visibleTasks.length;

  /// Trong [visibleCount]: máy không có trong danh sách gốc (MASTER).
  int get outsideMasterCount =>
      _visibleTasks.where((t) => t.outsideMaster).length;

  /// Chỉ xem máy ngoài danh sách gốc. Không còn máy nào như vậy (đã xử lý
  /// xong / đổi PIC, xưởng) thì coi như bỏ lọc, tránh danh sách trống.
  bool _onlyOutsideMaster = false;
  bool get onlyOutsideMaster => _onlyOutsideMaster && outsideMasterCount > 0;

  void toggleOnlyOutsideMaster() {
    _onlyOutsideMaster = !onlyOutsideMaster;
    _notify();
  }

  /// Máy hiện trong danh sách khu / khu (PIC + [onlyOutsideMaster]).
  Iterable<FixedAssetReplaceTask> get _listTasks => onlyOutsideMaster
      ? _picTasks.where((t) => t.outsideMaster)
      : _picTasks;

  /// Floor → A → AA của xưởng đang lọc (chỉ dòng có đủ vị trí thực tế).
  List<FixedAssetReplaceFloor> get floors {
    final byZone = <String, List<FixedAssetReplaceTask>>{};
    final locationOf = <String, FixedAssetAuditLocation>{};
    for (final task in _listTasks) {
      final location = fixedAssetReplaceLocationOf(task.row);
      if (location == null || !_inFac(location.fac)) continue;
      final key = fixedAssetReplaceZoneKey(location);
      (byZone[key] ??= <FixedAssetReplaceTask>[]).add(task);
      locationOf[key] ??= location;
    }

    // (fac|floor) -> A -> zones.
    final tree = <String, Map<String, List<FixedAssetReplaceZone>>>{};
    final floorOf = <String, (String, String)>{};
    for (final entry in byZone.entries) {
      final location = locationOf[entry.key]!;
      final zone = FixedAssetReplaceZone(location, entry.value);
      final floorKey = '${location.fac}|${location.floor}';
      floorOf[floorKey] = (location.fac, location.floor);
      ((tree[floorKey] ??= {})[location.positionA] ??= []).add(zone);
    }

    final floorKeys = tree.keys.toList()..sort(_natural);
    return [
      for (final fk in floorKeys)
        FixedAssetReplaceFloor(floorOf[fk]!.$1, floorOf[fk]!.$2, [
          for (final a in tree[fk]!.keys.toList()..sort(_natural))
            FixedAssetReplaceArea(
              a,
              tree[fk]![a]!..sort(
                (x, y) =>
                    _natural(x.location!.positionAA, y.location!.positionAA),
              ),
            ),
        ]),
    ];
  }

  /// Nhóm "Chưa rõ vị trí": *_Act thiếu Fac / Floor / A / AA. Xưởng đang
  /// lọc: gồm cả dòng không có Fac. null = không có máy nào.
  FixedAssetReplaceZone? get unknownZone {
    final tasks = [
      for (final t in _listTasks)
        if (fixedAssetReplaceLocationOf(t.row) == null &&
            (_inFac(t.row.facAct) || (t.row.facAct ?? '').isEmpty))
          t,
    ];
    return tasks.isEmpty ? null : FixedAssetReplaceZone(null, tasks);
  }

  /// Khu theo [FixedAssetReplaceZone.key] trong dữ liệu hiện tại (mọi xưởng
  /// với khu đã biết, theo PIC đang chọn); khu hết máy -> danh sách rỗng.
  FixedAssetReplaceZone zoneByKey(String key, FixedAssetReplaceZone fallback) {
    if (key.isEmpty) {
      return unknownZone ?? FixedAssetReplaceZone(null, const []);
    }
    final tasks = [
      for (final t in _listTasks)
        if (fixedAssetReplaceZoneKey(fixedAssetReplaceLocationOf(t.row)) ==
            key)
          t,
    ];
    return FixedAssetReplaceZone(fallback.location, tasks);
  }

  // ------------------------------------------------------------
  // TIẾN ĐỘ THAY QR (chỉ bộ nhớ, sống tới khi đóng tab "Thay QR")
  // ------------------------------------------------------------

  final Map<String, DateTime> _oldScannedAt = <String, DateTime>{};
  final Map<String, DateTime> _doneAt = <String, DateTime>{};

  /// Bước "Quét QR cũ" xong lúc nào (null = chưa).
  DateTime? oldScannedAt(FixedAssetReplaceTask task) => _oldScannedAt[task.code];

  /// Gỡ cờ thành công lúc nào (null = chưa).
  DateTime? doneAt(FixedAssetReplaceTask task) => _doneAt[task.code];

  bool isDone(FixedAssetReplaceTask task) => _doneAt.containsKey(task.code);

  /// Máy chưa xong kế tiếp trong khu [zoneKey] (sau [current], vòng về đầu);
  /// null = khu đã xong hết.
  FixedAssetReplaceTask? nextTask(
    String zoneKey,
    FixedAssetReplaceTask current,
  ) {
    final tasks = zoneByKey(
      zoneKey,
      FixedAssetReplaceZone(current.location, const []),
    ).tasks;
    final pending = [
      for (final t in tasks)
        if (!isDone(t) && t.code != current.code) t,
    ];
    if (pending.isEmpty) return null;
    final index = tasks.indexWhere((t) => t.code == current.code);
    if (index < 0) return pending.first;
    for (final t in [...tasks.skip(index + 1), ...tasks.take(index)]) {
      if (pending.contains(t)) return t;
    }
    return pending.first;
  }

  /// Bước QR cũ: chỉ kiểm ở FE (mã máy + vị trí = *_Qr), không gọi save.
  /// null = đúng (đã ghi nhận), còn lại = QR sai (camera quét tiếp).
  FixedAssetReplaceScanError? scanOldQr(
    FixedAssetReplaceTask task,
    String rawQr,
  ) {
    final qr = parseFixedAssetQr(rawQr);
    if (qr.machineCode.isEmpty) {
      return const FixedAssetReplaceScanError(FixedAssetReplaceStrings.invalidQr);
    }
    if (!task.isMachine(qr.machineCode) || !task.isOldQr(qr)) {
      return _mismatch(qr, task, task.oldQrShort);
    }
    _oldScannedAt[task.code] = DateTime.now();
    _notify();
    return null;
  }

  /// Ảnh lúc quét đúng QR cũ: POST /audits/{auditId}/photo type=before.
  /// Lỗi thử lại 1 lần. false = vẫn lỗi (caller báo nhỏ); không có id / không
  /// có frame: bỏ qua (true).
  Future<bool> uploadBeforePhoto(
    FixedAssetReplaceTask task,
    Future<Uint8List?> photo, {
    required String userId,
    required String rawQr,
  }) async {
    final bytes = await _photoBytes(photo);
    if (bytes == null) {
      debugPrint('[FA-PHOTO] before upload fail(no photo bytes)');
      return true;
    }
    final qr = FixedAssetApi.cleanRawQr(rawQr);
    final auditId = _auditIdOf(task);
    if (auditId == null) {
      // Chưa có auditId: giữ bytes, upload ngay khi lần tải sau có id.
      debugPrint(
        '[FA-PHOTO] before upload pending(no auditId yet for '
        '${task.machineCode}, ${bytes.length} bytes kept)',
      );
      _pendingBefore.remove(task.code)?.done.complete(true);
      final pending = _PendingBeforePhoto(bytes, userId, qr);
      _pendingBefore[task.code] = pending;
      unawaited(load(silent: true));
      return pending.done.future;
    }
    return _postBeforePhoto(task.machineCode, auditId, bytes, userId, qr);
  }

  /// Ảnh bước QR cũ chờ auditId (theo [FixedAssetReplaceTask.code]).
  final Map<String, _PendingBeforePhoto> _pendingBefore =
      <String, _PendingBeforePhoto>{};

  /// auditId mới nhất của máy (danh sách vừa tải, rồi tới dòng của [task]).
  String? _auditIdOf(FixedAssetReplaceTask task) {
    String? valid(String? id) =>
        id == null || id.trim().isEmpty ? null : id.trim();
    for (final t in _tasks) {
      if (t.code != task.code) continue;
      final id = valid(t.row.auditId);
      if (id != null) return id;
    }
    return valid(task.row.auditId);
  }

  /// Sau mỗi lần tải: upload các ảnh đang chờ đã có auditId.
  void _flushPendingBefore() {
    if (_pendingBefore.isEmpty) return;
    for (final t in _tasks) {
      final pending = _pendingBefore[t.code];
      if (pending == null) continue;
      final auditId = _auditIdOf(t);
      if (auditId == null) continue;
      _pendingBefore.remove(t.code);
      unawaited(
        _postBeforePhoto(
          t.machineCode,
          auditId,
          pending.bytes,
          pending.userId,
          pending.qr,
        ).then(pending.done.complete),
      );
    }
  }

  /// POST /audits/{auditId}/photo?type=before&qr=...; lỗi thử lại 1 lần.
  Future<bool> _postBeforePhoto(
    String machineCode,
    String auditId,
    Uint8List bytes,
    String userId,
    String qr,
  ) async {
    for (var attempt = 1; attempt <= 2; attempt++) {
      debugPrint(
        '[FA-PHOTO] before upload start #$attempt '
        '(auditId=$auditId, machine=$machineCode, qr="$qr", '
        '${bytes.length} bytes)',
      );
      try {
        await api.uploadAuditPhoto(
          auditId: auditId,
          userId: userId,
          photo: bytes,
          type: FixedAssetApi.photoTypeBefore,
          qr: qr,
        );
        debugPrint('[FA-PHOTO] before upload ok (auditId=$auditId)');
        return true;
      } catch (error) {
        debugPrint(
          '[FA-PHOTO] before upload fail(#$attempt: '
          '${fixedAssetErrorText(error)})',
        );
      }
    }
    return false;
  }

  /// Bước QR mới: kiểm ở FE (đúng máy, vị trí = *_Act) rồi
  /// POST /audit (MANUAL, vị trí chọn = *_Act). Chỉ tính xong khi backend gỡ
  /// cờ. Không hỏi "Máy đã dời?". error null = xong; QR sai: camera quét
  /// tiếp; POST lỗi / chưa gỡ cờ: [FixedAssetReplaceScanError.apiFailed].
  ///
  /// [photo]: JPEG chụp lúc đọc được QR; gửi kèm (multipart) khi QR hợp lệ.
  /// Chụp lỗi / quá 5MB: vẫn gửi, không kèm ảnh.
  Future<FixedAssetReplaceScanOutcome> scanNewQr(
    FixedAssetReplaceTask task,
    String rawQr, {
    required String userId,
    required String userName,
    Future<Uint8List?>? photo,
  }) async {
    final location = task.location;
    if (location == null) {
      return const FixedAssetReplaceScanOutcome(
        FixedAssetReplaceScanError(
          FixedAssetReplaceStrings.unknownAct,
          apiFailed: true,
        ),
      );
    }

    final qr = parseFixedAssetQr(rawQr);
    if (qr.machineCode.isEmpty) {
      return const FixedAssetReplaceScanOutcome(
        FixedAssetReplaceScanError(FixedAssetReplaceStrings.invalidQr),
      );
    }
    // Chỉ cần QR = vị trí thực tế (kể cả khi trùng QR cũ: tem vốn đã đúng).
    if (!task.isMachine(qr.machineCode) || !task.qrMatchesAct(qr)) {
      return FixedAssetReplaceScanOutcome(_mismatch(qr, task, task.actShort));
    }

    final photoBytes = await _photoBytes(photo);
    if (_disposed) return const FixedAssetReplaceScanOutcome();

    final qrCheck = fixedAssetManualQrCheck(qr, location);
    final FixedAssetAuditSaveResponse result;
    try {
      result = await api.saveAudit(
        fac: location.fac,
        floor: location.floor,
        positionA: location.positionA,
        positionAA: location.positionAA,
        machineCode: task.machineCode,
        userId: userId,
        userName: userName,
        mode: 'MANUAL',
        qrFloor: qrCheck.floor,
        // QR mới không in A: dùng A thực tế (QR in cho đúng vị trí này), để
        // backend không phải tra A từ MAP.
        qrPositionA: qrCheck.positionA ?? location.positionA,
        qrPositionAA: qrCheck.positionAA,
        qrLocationMismatch: false,
        qrReplace: true,
        photo: photoBytes,
        qrRaw: rawQr,
      );
    } catch (error) {
      final text = fixedAssetErrorText(error);
      // 400 "không có trong danh sách": báo trên camera, quét lại được.
      return FixedAssetReplaceScanOutcome(
        FixedAssetReplaceScanError(
          fixedAssetIsNotInListError(text)
              ? text
              : FixedAssetReplaceStrings.saveFailed(text),
          apiFailed: !fixedAssetIsNotInListError(text),
        ),
      );
    }
    if (_disposed) return const FixedAssetReplaceScanOutcome();

    // Backend: vẫn là tem cũ -> QR sai, quét tiếp.
    if (result.qrLabelNotReplaced) {
      return FixedAssetReplaceScanOutcome(_mismatch(qr, task, task.actShort));
    }
    final cleared =
        (result.saved || result.alreadyAudited) &&
        !result.needsQrReprint &&
        !result.requiresConfirmation &&
        !result.pendingQrReplace;
    if (!cleared) {
      return FixedAssetReplaceScanOutcome(
        FixedAssetReplaceScanError(
          FixedAssetReplaceStrings.notCleared(result.message.trim()),
          apiFailed: true,
        ),
      );
    }
    final receivedAt = DateTime.now();
    _doneAt[task.code] = receivedAt;
    _notify();
    final photo3 = result.photo3;
    // ?v= = lúc nhận response (không dùng updatedAt: có thể chỉ là ngày /
    // bản ghi cũ khi alreadyAudited, chụp lại vẫn ra URL trùng).
    return result.photoSaved && photo3 != null
        ? FixedAssetReplaceScanOutcome.photo(
            FixedAssetApi.photoUrl(photo3, version: receivedAt),
          )
        : const FixedAssetReplaceScanOutcome.photoFailed();
  }

  /// Ảnh chụp lúc quét; null = không có / lỗi / quá giới hạn backend.
  static Future<Uint8List?> _photoBytes(Future<Uint8List?>? photo) async {
    if (photo == null) return null;
    try {
      final bytes = await photo.timeout(
        const Duration(seconds: 3),
        onTimeout: () => null,
      );
      if (bytes == null || bytes.isEmpty) return null;
      if (bytes.length > FixedAssetApi.maxPhotoBytes) {
        debugPrint('Replace QR photo too large: ${bytes.length} bytes');
        return null;
      }
      return bytes;
    } catch (error) {
      debugPrint('Replace QR photo error: $error');
      return null;
    }
  }

  /// "QR không khớp: đang quét {mã · AA}, cần {mã · [expected]}".
  static FixedAssetReplaceScanError _mismatch(
    FixedAssetQrData qr,
    FixedAssetReplaceTask task,
    String expected,
  ) {
    final aa = qr.positionAA.trim();
    final scanned = aa.isEmpty ? qr.machineCode : '${qr.machineCode} · $aa';
    return FixedAssetReplaceScanError(
      FixedAssetReplaceStrings.mismatch(
        scanned,
        '${task.machineCode} · $expected',
      ),
    );
  }

  /// So sánh chuỗi có số theo giá trị số ("A2" < "A10").
  static int _natural(String a, String b) {
    final re = RegExp(r'(\d+)|(\D+)');
    final pa = re.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
    final pb = re.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
    for (var i = 0; i < pa.length && i < pb.length; i++) {
      final na = int.tryParse(pa[i]);
      final nb = int.tryParse(pb[i]);
      final c = na != null && nb != null
          ? na.compareTo(nb)
          : pa[i].compareTo(pb[i]);
      if (c != 0) return c;
    }
    return pa.length.compareTo(pb.length);
  }
}
