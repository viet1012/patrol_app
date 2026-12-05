import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import 'package:chuphinh/core/api/api_config.dart';
import 'package:chuphinh/core/network/dio_client.dart';

/// Một máy trên bản vẽ: polygon (toạ độ trang PDF) + khung bao để đặt nhãn.
class LayoutMachine {
  final String id;
  final Path path;
  final Rect bounds;

  const LayoutMachine({
    required this.id,
    required this.path,
    required this.bounds,
  });
}

/// Layout 1 xưởng do backlog-web xuất (`npm run export:spatrol`).
///
/// Nguồn chính: BE `GET /api/machine-layout/{file}` (thư mục
/// app.storage.machine-layout-dir), sửa layout bên backlog-web là app thấy
/// ngay, không cần build lại. BE lỗi / chưa có file: dùng bản dự phòng đóng
/// gói trong app (assets/maps/layout, tạo bằng tool/extract_machine_layouts).
class MachineLayout {
  final String id;
  final String name;
  final String title;
  final int version;

  /// Vùng bản vẽ (toạ độ trang) mà ảnh nền phủ lên.
  final Rect crop;
  final Size imageSize;

  /// Ảnh nhỏ (min-pool, nét không nhoà) cho lúc xem toàn cảnh; null = chỉ
  /// có ảnh gốc.
  final Size? overviewSize;
  final Map<String, LayoutMachine> machines;

  /// true = tải từ BE; false = bản dự phòng trong app.
  final bool remote;

  /// URL (remote) hoặc đường dẫn asset của ảnh gốc / ảnh overview.
  final String _imageSrc;
  final String? _overviewSrc;

  const MachineLayout._({
    required this.id,
    required this.name,
    required this.title,
    required this.version,
    required this.crop,
    required this.imageSize,
    required this.machines,
    required this.remote,
    required String imageSrc,
    String? overviewSrc,
    this.overviewSize,
  }) : _imageSrc = imageSrc,
       _overviewSrc = overviewSrc;

  bool get hasOverview => _overviewSrc != null;

  /// Ảnh gốc; [cacheWidth] giảm kích thước khi decode.
  ImageProvider image({int? cacheWidth}) =>
      ResizeImage.resizeIfNeeded(cacheWidth, null, _provider(_imageSrc));

  ImageProvider? overview() =>
      _overviewSrc == null ? null : _provider(_overviewSrc);

  ImageProvider _provider(String src) =>
      remote ? NetworkImage(src) : AssetImage(src) as ImageProvider;

  /// "Fac A" -> "Xưởng A"; tên lạ giữ nguyên.
  String get shortName {
    final m = RegExp(r'([A-Z])$').firstMatch(name.trim());
    return m == null ? name : 'Xưởng ${m[1]}';
  }

  // ============================================================
  // LOAD
  // ============================================================

  static const _remoteDir = '/api/machine-layout/';
  static const _assetDir = 'assets/maps/layout/';
  static Future<List<MachineLayout>>? _cache;

  /// Tải 1 lần cho cả phiên (polygon parse sẵn thành Path).
  static Future<List<MachineLayout>> loadAll() {
    return _cache ??= _loadAll().catchError((Object e) {
      _cache = null;
      throw e;
    });
  }

  /// Bỏ cache để lần [loadAll] sau tải lại từ BE (nút "Tải lại").
  static void clearCache() => _cache = null;

  static Future<List<MachineLayout>> _loadAll() async {
    try {
      final remote = await _load(remote: true);
      if (remote.isNotEmpty) return remote;
    } catch (e) {
      debugPrint('MachineLayout: BE lỗi, dùng bản trong app ($e)');
    }
    return _load(remote: false);
  }

  /// Chỉ lấy tên file: index/JSON có thể ghi "assets/maps/layout/x.png"
  /// (định dạng cũ) hoặc "x.png"; cả hai đều đọc cùng thư mục với index.
  static String _fileName(String path) => path.split('/').last;

  static Future<List<MachineLayout>> _load({required bool remote}) async {
    Future<String> read(String file) =>
        remote ? _getRemote(file) : rootBundle.loadString('$_assetDir$file');

    final index = jsonDecode(await read('index.json')) as List;
    return Future.wait([
      for (final item in index.cast<Map<String, dynamic>>())
        read(_fileName((item['asset'] ?? '${item['id']}.json') as String)).then(
          (raw) => MachineLayout._fromJson(
            jsonDecode(raw) as Map<String, dynamic>,
            remote: remote,
          ),
        ),
    ]);
  }

  static Future<String> _getRemote(String file) async {
    final res = await DioClient.dio.get<List<int>>(
      '$_remoteDir${Uri.encodeComponent(file)}',
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 20),
      ),
    );
    if (res.statusCode != 200 || res.data == null) {
      throw Exception('HTTP ${res.statusCode} $file');
    }
    return utf8.decode(res.data!);
  }

  /// Ảnh: URL đầy đủ tới BE (?v=version để cache ảnh trong app cũng đổi
  /// khi layout được xuất lại) hoặc đường dẫn asset.
  static String _src(
    String path, {
    required bool remote,
    required int version,
  }) {
    final file = _fileName(path);
    return remote
        ? '${ApiConfig.baseUrl}$_remoteDir${Uri.encodeComponent(file)}?v=$version'
        : '$_assetDir$file';
  }

  factory MachineLayout._fromJson(
    Map<String, dynamic> json, {
    required bool remote,
  }) {
    List<double> nums(dynamic v) => [
      for (final n in v as List) (n as num).toDouble(),
    ];

    final crop = nums(json['crop']);
    final size = nums(json['imageSize']);
    final machines = <String, LayoutMachine>{};

    (json['m'] as Map<String, dynamic>).forEach((id, raw) {
      final m = raw as Map<String, dynamic>;
      final boxes = [for (final b in m['b'] as List) nums(b)];
      final polys = (m['p'] as List?) ?? const [];
      final path = Path()..fillType = PathFillType.evenOdd;

      // p: [polygon][ring][point]; polygon thiếu thì dùng hình chữ nhật b.
      final n = polys.length > boxes.length ? polys.length : boxes.length;
      for (var i = 0; i < n; i++) {
        if (i < polys.length && polys[i] != null) {
          for (final ring in polys[i] as List) {
            final pts = [
              for (final p in ring as List) Offset(nums(p)[0], nums(p)[1]),
            ];
            if (pts.length > 2) path.addPolygon(pts, true);
          }
        } else if (i < boxes.length) {
          final b = boxes[i];
          path.addRect(Rect.fromLTWH(b[0], b[1], b[2], b[3]));
        }
      }

      final b0 = boxes.first;
      machines[id] = LayoutMachine(
        id: id,
        path: path,
        bounds: Rect.fromLTWH(b0[0], b0[1], b0[2], b0[3]),
      );
    });

    final id = json['id'] as String;
    final version = (json['version'] as num?)?.toInt() ?? 0;
    final overview = json['overview'] as String?;
    return MachineLayout._(
      id: id,
      name: (json['name'] ?? id) as String,
      title: (json['title'] ?? '') as String,
      version: version,
      crop: Rect.fromLTWH(crop[0], crop[1], crop[2], crop[3]),
      imageSize: Size(size[0], size[1]),
      remote: remote,
      imageSrc: _src(
        (json['image'] ?? '$id.png') as String,
        remote: remote,
        version: version,
      ),
      overviewSrc: overview == null
          ? null
          : _src(overview, remote: remote, version: version),
      overviewSize: json['overviewSize'] == null
          ? null
          : Size(nums(json['overviewSize'])[0], nums(json['overviewSize'])[1]),
      machines: machines,
    );
  }
}

/// Mã máy trong chuỗi (A-005, A-1564-1, SOF_060...).
final RegExp _codePattern = RegExp(r'[A-Z]+[-_]\d+[A-Z]*(?:-[A-Z0-9]+)*');

/// Khoá so khớp mã máy giữa report và layout: upper-case, bỏ số 0 đầu của
/// phần số (A-005 == A-5), "_" coi như "-". '' = không có mã máy.
String machineMatchKey(String raw) {
  final m = _codePattern.firstMatch(raw.toUpperCase());
  if (m == null) return '';
  return m[0]!
      .replaceAll('_', '-')
      .replaceFirstMapped(RegExp(r'-0+(\d)'), (g) => '-${g[1]}');
}
