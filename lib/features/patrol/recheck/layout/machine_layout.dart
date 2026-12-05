import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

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

/// Layout 1 xưởng, sinh từ backlog-web bằng tool/extract_machine_layouts.dart.
class MachineLayout {
  final String id;
  final String name;
  final String title;

  /// Vùng bản vẽ (toạ độ trang) mà ảnh nền phủ lên.
  final Rect crop;
  final String imageAsset;
  final Size imageSize;

  /// Ảnh nhỏ (min-pool, nét không nhoà) cho lúc xem toàn cảnh; null = chỉ
  /// có ảnh gốc.
  final String? overviewAsset;
  final Size? overviewSize;
  final Map<String, LayoutMachine> machines;

  const MachineLayout({
    required this.id,
    required this.name,
    required this.title,
    required this.crop,
    required this.imageAsset,
    required this.imageSize,
    required this.machines,
    this.overviewAsset,
    this.overviewSize,
  });

  /// "Fac A" -> "Xưởng A"; tên lạ giữ nguyên.
  String get shortName {
    final m = RegExp(r'([A-Z])$').firstMatch(name.trim());
    return m == null ? name : 'Xưởng ${m[1]}';
  }

  static const _indexAsset = 'assets/maps/layout/index.json';
  static Future<List<MachineLayout>>? _cache;

  /// Tải 1 lần cho cả phiên (polygon parse sẵn thành Path).
  static Future<List<MachineLayout>> loadAll() {
    return _cache ??= _loadAll().catchError((Object e) {
      _cache = null;
      throw e;
    });
  }

  static Future<List<MachineLayout>> _loadAll() async {
    final index = jsonDecode(await rootBundle.loadString(_indexAsset)) as List;
    return Future.wait([
      for (final item in index)
        rootBundle
            .loadString((item as Map)['asset'] as String)
            .then(
              (raw) => MachineLayout._fromJson(
                jsonDecode(raw) as Map<String, dynamic>,
              ),
            ),
    ]);
  }

  factory MachineLayout._fromJson(Map<String, dynamic> json) {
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

    return MachineLayout(
      id: json['id'] as String,
      name: (json['name'] ?? json['id']) as String,
      title: (json['title'] ?? '') as String,
      crop: Rect.fromLTWH(crop[0], crop[1], crop[2], crop[3]),
      imageAsset: json['image'] as String,
      imageSize: Size(size[0], size[1]),
      overviewAsset: json['overview'] as String?,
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
