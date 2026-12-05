// Tách layout máy từ các file HTML của backlog-web thành asset cho app.
//
//   dart run tool/extract_machine_layouts.dart \
//     D:/Viet/WEB/backlog-web/public/machine-layout-factory-a.html \
//     D:/Viet/WEB/backlog-web/public/machine-layout-factory-b.html \
//     D:/Viet/WEB/backlog-web/public/machine-layout-factory-c.html
//
// Mỗi file sinh ra <id>.png (ảnh bản vẽ), <id>_overview.png và <id>.json
// (crop + polygon máy, bỏ field chỉ dùng cho editor). Ghi thêm index.json
// liệt kê các layout theo thứ tự tham số.
//
// Mặc định ghi vào assets/maps/layout (bản dự phòng đóng gói trong app).
// Thêm `--out <thư mục>` để ghi thẳng vào thư mục BE phục vụ qua
// /api/machine-layout (app.storage.machine-layout-dir), vd:
//   dart run tool/extract_machine_layouts.dart --out D:/Viet/Backlog/spatrol/machine-layout <html>...
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Prefix đường dẫn ghi trong JSON (app chỉ dùng tên file cuối cùng, nên
/// giữ nguyên dù ghi ra thư mục nào).
const _assetDir = 'assets/maps/layout';
const _start = 'const LAYOUT = ';

/// Chiều rộng ảnh overview (xem toàn cảnh trên điện thoại).
const _overviewWidth = 1800;

/// Thu nhỏ bằng cách lấy điểm TỐI nhất mỗi ô (min-pool) thay vì trung bình:
/// nét 1px của bản vẽ không bị nhoà thành xám khi xem toàn cảnh.
(Uint8List, int, int) _overview(Uint8List png) {
  final src = img.decodePng(png)!;
  // Ảnh palette (xưởng B): pixel chỉ chứa chỉ số màu -> tra bảng màu.
  final pal = src.palette;
  final hasAlpha = pal != null ? pal.numChannels > 3 : src.numChannels > 3;
  final w = math.min(_overviewWidth, src.width);
  final h = (src.height * w / src.width).round();
  final out = img.Image(width: w, height: h, numChannels: 1);
  for (var y = 0; y < h; y++) {
    final y0 = y * src.height ~/ h;
    final y1 = math.max(y0 + 1, (y + 1) * src.height ~/ h);
    for (var x = 0; x < w; x++) {
      final x0 = x * src.width ~/ w;
      final x1 = math.max(x0 + 1, (x + 1) * src.width ~/ w);
      var v = 255;
      for (var yy = y0; yy < y1 && v > 0; yy++) {
        for (var xx = x0; xx < x1; xx++) {
          final p = src.getPixel(xx, yy);
          final num lum;
          final num a;
          if (pal != null) {
            final i = p.index.toInt();
            lum = (pal.getRed(i) + pal.getGreen(i) + pal.getBlue(i)) / 3;
            a = hasAlpha ? pal.getAlpha(i) : 255;
          } else {
            lum = (p.r + p.g + p.b) / 3;
            a = hasAlpha ? p.a : 255;
          }
          // Trộn lên trắng: trong suốt -> 255, đặc -> độ sáng của nét.
          final l = (255 - a * (255 - lum) / 255).round();
          if (l < v) v = l;
        }
      }
      out.setPixelRgb(x, y, v, v, v);
    }
  }
  return (img.encodePng(out, level: 9), w, h);
}

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln(
      'Usage: dart run tool/extract_machine_layouts.dart <html>...',
    );
    exit(64);
  }
  var outDir = _assetDir;
  final inputs = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--out' && i + 1 < args.length) {
      outDir = args[++i];
    } else {
      inputs.add(args[i]);
    }
  }
  Directory(outDir).createSync(recursive: true);

  final index = <Map<String, Object?>>[];
  for (final path in inputs) {
    final html = File(path).readAsStringSync();
    final i = html.indexOf(_start);
    if (i < 0) throw FormatException('Không thấy "$_start" trong $path');
    final end = html.indexOf('};', i);
    final layout =
        jsonDecode(html.substring(i + _start.length, end + 1))
            as Map<String, dynamic>;

    final id = layout['id'] as String;
    final dataUrl = layout['imageUrl'] as String;
    final png = base64Decode(dataUrl.substring(dataUrl.indexOf(',') + 1));
    // IHDR: width/height big-endian tại byte 16..23.
    final width = (png[16] << 24) | (png[17] << 16) | (png[18] << 8) | png[19];
    final height = (png[20] << 24) | (png[21] << 16) | (png[22] << 8) | png[23];
    File('$outDir/$id.png').writeAsBytesSync(png);
    final (ovPng, ovW, ovH) = _overview(png);
    File('$outDir/${id}_overview.png').writeAsBytesSync(ovPng);

    final machines = <String, Object?>{
      for (final e in (layout['m'] as Map<String, dynamic>).entries)
        e.key: {
          'b': (e.value as Map)['b'],
          if ((e.value as Map)['p'] != null) 'p': (e.value as Map)['p'],
        },
    };
    final out = {
      'id': id,
      'name': layout['name'],
      'title': layout['drawingTitle'],
      'version': layout['version'],
      'crop': layout['crop'],
      'image': '$_assetDir/$id.png',
      'imageSize': [width, height],
      'overview': '$_assetDir/${id}_overview.png',
      'overviewSize': [ovW, ovH],
      'm': machines,
    };
    File('$outDir/$id.json').writeAsStringSync(jsonEncode(out));
    index.add({'id': id, 'name': layout['name'], 'asset': '$_assetDir/$id.json'});
    stdout.writeln(
      '$id: ${machines.length} máy, ảnh ${width}x$height, v${layout['version']}',
    );
  }
  File('$outDir/index.json').writeAsStringSync(jsonEncode(index));
}
