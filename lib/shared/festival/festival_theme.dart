import 'package:flutter/material.dart';

/// Các mùa lễ hội Việt Nam được trang trí trên UI.
enum Festival {
  none,
  newYear, // Tết Dương lịch
  tet, // Tết Nguyên Đán
  womenDayMar, // 8/3
  reunification, // 30/4 – 1/5
  nationalDay, // 2/9
  midAutumn, // Trung Thu
  womenDayOct, // 20/10
  christmas, // Giáng Sinh
}

/// Hoạ tiết chuyển động tương ứng từng lễ.
enum FestivalMotif { none, blossom, lantern, snow, sparkle, star, petal }

/// Bảng ngày âm lịch đã quy đổi (Tết = mùng 1 tháng Giêng, Trung Thu = rằm
/// tháng Tám). Hết bảng thì bỏ qua 2 lễ này, các lễ dương lịch vẫn chạy.
abstract final class _LunarTable {
  static final Map<int, DateTime> tet = {
    2025: DateTime(2025, 1, 29),
    2026: DateTime(2026, 2, 17),
    2027: DateTime(2027, 2, 6),
    2028: DateTime(2028, 1, 26),
    2029: DateTime(2029, 2, 13),
    2030: DateTime(2030, 2, 3),
    2031: DateTime(2031, 1, 23),
    2032: DateTime(2032, 2, 11),
    2033: DateTime(2033, 1, 31),
    2034: DateTime(2034, 2, 19),
    2035: DateTime(2035, 2, 8),
  };

  static final Map<int, DateTime> midAutumn = {
    2025: DateTime(2025, 10, 6),
    2026: DateTime(2026, 9, 25),
    2027: DateTime(2027, 9, 15),
    2028: DateTime(2028, 10, 3),
    2029: DateTime(2029, 9, 22),
    2030: DateTime(2030, 9, 12),
    2031: DateTime(2031, 10, 1),
    2032: DateTime(2032, 9, 19),
    2033: DateTime(2033, 9, 8),
    2034: DateTime(2034, 9, 27),
    2035: DateTime(2035, 9, 16),
  };
}

/// Toàn bộ thông số hiển thị của một mùa lễ.
@immutable
class FestivalTheme {
  final Festival festival;

  /// Năm hiển thị trong câu chúc (năm âm lịch với Tết).
  final int year;

  /// 3 màu nền (trên-trái -> dưới-phải), luôn tối để card màu nổi rõ.
  final List<Color> background;
  final Color appBar;

  /// Màu nhấn chính (viền câu chúc, ornament) và màu thứ 2 cho gradient chữ.
  final Color accent;
  final Color accentDeep;

  final FestivalMotif motif;

  const FestivalTheme._({
    required this.festival,
    required this.year,
    required this.background,
    required this.appBar,
    required this.accent,
    required this.accentDeep,
    required this.motif,
  });

  bool get isActive => festival != Festival.none;

  /// Tính 1 lần cho cả phiên. Web cho phép ép lễ bằng `?festival=tet`
  /// (xem [_aliases]) hoặc tắt bằng `?festival=off`.
  static final FestivalTheme current = FestivalTheme.resolve(
    DateTime.now(),
    override: _overrideFromUrl(),
  );

  factory FestivalTheme.resolve(DateTime now, {String? override}) {
    final today = DateTime(now.year, now.month, now.day);

    if (override != null) {
      final forced = _aliases[override.trim().toLowerCase()];
      if (forced != null) {
        return FestivalTheme.of(forced, _yearFor(forced, today));
      }
    }

    final festival = _detect(today);
    return FestivalTheme.of(festival, _yearFor(festival, today));
  }

  factory FestivalTheme.of(Festival festival, int year) {
    switch (festival) {
      case Festival.tet:
        return FestivalTheme._(
          festival: festival,
          year: year,
          background: const [
            Color(0xFF1C0507),
            Color(0xFF3A0B10),
            Color(0xFF571513),
          ],
          appBar: const Color(0xFF230709),
          accent: const Color(0xFFFFD27A),
          accentDeep: const Color(0xFFFFA94D),
          motif: FestivalMotif.blossom,
        );
      case Festival.midAutumn:
        return FestivalTheme._(
          festival: festival,
          year: year,
          background: const [
            Color(0xFF070B1F),
            Color(0xFF131A3C),
            Color(0xFF252A5A),
          ],
          appBar: const Color(0xFF080C22),
          accent: const Color(0xFFFFD58A),
          accentDeep: const Color(0xFFFF9E57),
          motif: FestivalMotif.lantern,
        );
      case Festival.christmas:
        return FestivalTheme._(
          festival: festival,
          year: year,
          // Nền gần đen hơi ấm để card màu (san hô, vàng, tím) nổi rõ; đỏ
          // việt quất chỉ ở AppBar + quầng sáng trên đầu, không phủ cả nền.
          background: const [
            Color(0xFF110C0E),
            Color(0xFF181114),
            Color(0xFF1E1417),
          ],
          appBar: const Color(0xFF3A1219),
          accent: const Color(0xFFFFF3DF),
          accentDeep: const Color(0xFFE9C27D),
          motif: FestivalMotif.snow,
        );
      case Festival.newYear:
        return FestivalTheme._(
          festival: festival,
          year: year,
          background: const [
            Color(0xFF0A0A1F),
            Color(0xFF19143D),
            Color(0xFF2C1B4D),
          ],
          appBar: const Color(0xFF0B0B22),
          accent: const Color(0xFFFFE08A),
          accentDeep: const Color(0xFFFF9EC4),
          motif: FestivalMotif.sparkle,
        );
      case Festival.reunification:
      case Festival.nationalDay:
        return FestivalTheme._(
          festival: festival,
          year: year,
          background: const [
            Color(0xFF180607),
            Color(0xFF310A0D),
            Color(0xFF4A1011),
          ],
          appBar: const Color(0xFF1E0709),
          accent: const Color(0xFFFFDA44),
          accentDeep: const Color(0xFFFFB13D),
          motif: FestivalMotif.star,
        );
      case Festival.womenDayMar:
      case Festival.womenDayOct:
        return FestivalTheme._(
          festival: festival,
          year: year,
          background: const [
            Color(0xFF1C0A19),
            Color(0xFF34122D),
            Color(0xFF4B1A3F),
          ],
          appBar: const Color(0xFF210C1E),
          accent: const Color(0xFFFFC2D4),
          accentDeep: const Color(0xFFFF8FB1),
          motif: FestivalMotif.petal,
        );
      case Festival.none:
        return FestivalTheme._(
          festival: festival,
          year: year,
          background: const [
            Color(0xFF0F2027),
            Color(0xFF203A43),
            Color(0xFF2C5364),
          ],
          appBar: const Color(0xFF0F2027),
          accent: Colors.lightBlueAccent,
          accentDeep: Colors.lightBlueAccent,
          motif: FestivalMotif.none,
        );
    }
  }

  // ============================================================
  // GREETING
  // ============================================================

  /// Câu chúc theo ngôn ngữ app (`ja` hoặc mặc định tiếng Việt).
  String greeting(String languageCode) {
    final ja = languageCode == 'ja';
    switch (festival) {
      case Festival.tet:
        return ja
            ? '新春のお慶び · ${_canChiJa(year)}年'
            : 'Chúc Mừng Năm Mới · Xuân ${_canChiVi(year)}';
      case Festival.newYear:
        return ja ? '$year年 あけましておめでとう' : 'Chúc Mừng Năm Mới $year';
      case Festival.midAutumn:
        return ja ? '中秋節おめでとうございます' : 'Trung Thu An Vui · Rằm Tháng Tám';
      case Festival.christmas:
        return ja ? 'メリークリスマス' : 'Giáng Sinh An Lành · Merry Christmas';
      case Festival.reunification:
        return ja ? '南部解放記念日 · メーデー' : 'Mừng Đại Lễ 30/4 – 1/5';
      case Festival.nationalDay:
        return ja ? 'ベトナム建国記念日 · 9月2日' : 'Mừng Quốc Khánh 2/9';
      case Festival.womenDayMar:
        return ja ? '国際女性デー · 3月8日' : 'Chúc Mừng Ngày Quốc Tế Phụ Nữ 8/3';
      case Festival.womenDayOct:
        return ja
            ? 'ベトナム女性の日 · 10月20日'
            : 'Chúc Mừng Ngày Phụ Nữ Việt Nam 20/10';
      case Festival.none:
        return '';
    }
  }

  static const _stemsVi = [
    'Giáp',
    'Ất',
    'Bính',
    'Đinh',
    'Mậu',
    'Kỷ',
    'Canh',
    'Tân',
    'Nhâm',
    'Quý',
  ];
  static const _branchesVi = [
    'Tý',
    'Sửu',
    'Dần',
    'Mão',
    'Thìn',
    'Tỵ',
    'Ngọ',
    'Mùi',
    'Thân',
    'Dậu',
    'Tuất',
    'Hợi',
  ];
  static const _stemsJa = '甲乙丙丁戊己庚辛壬癸';
  static const _branchesJa = '子丑寅卯辰巳午未申酉戌亥';

  static String _canChiVi(int y) =>
      '${_stemsVi[(y + 6) % 10]} ${_branchesVi[(y + 8) % 12]}';
  static String _canChiJa(int y) =>
      '${_stemsJa[(y + 6) % 10]}${_branchesJa[(y + 8) % 12]}';

  // ============================================================
  // CALENDAR
  // ============================================================

  static bool _within(DateTime d, DateTime center, int before, int after) =>
      !d.isBefore(center.subtract(Duration(days: before))) &&
      !d.isAfter(center.add(Duration(days: after)));

  static bool _between(DateTime d, int m1, int d1, int m2, int d2) {
    final v = d.month * 100 + d.day;
    final a = m1 * 100 + d1;
    final b = m2 * 100 + d2;
    return a <= b ? (v >= a && v <= b) : (v >= a || v <= b);
  }

  /// Ưu tiên lễ âm lịch (Tết, Trung Thu) khi trùng khoảng với lễ dương lịch.
  static Festival _detect(DateTime d) {
    final tet = _LunarTable.tet[d.year];
    // Không khí Tết: ~2 tuần trước (sắm Tết, ông Công ông Táo) tới mùng 10.
    if (tet != null && _within(d, tet, 14, 9)) return Festival.tet;

    final moon = _LunarTable.midAutumn[d.year];
    if (moon != null && _within(d, moon, 10, 2)) return Festival.midAutumn;

    if (_between(d, 12, 29, 1, 3)) return Festival.newYear;
    if (_between(d, 12, 1, 12, 28)) return Festival.christmas;
    if (_between(d, 3, 6, 3, 9)) return Festival.womenDayMar;
    if (_between(d, 4, 26, 5, 2)) return Festival.reunification;
    if (_between(d, 8, 30, 9, 3)) return Festival.nationalDay;
    if (_between(d, 10, 18, 10, 21)) return Festival.womenDayOct;
    return Festival.none;
  }

  static int _yearFor(Festival f, DateTime d) {
    if (f == Festival.newYear && d.month == 12) return d.year + 1;
    // Tết ép bằng URL vào cuối năm -> chào năm âm lịch kế tiếp.
    if (f == Festival.tet && d.month >= 6) return d.year + 1;
    return d.year;
  }

  static const Map<String, Festival> _aliases = {
    'off': Festival.none,
    'none': Festival.none,
    'tet': Festival.tet,
    'newyear': Festival.newYear,
    'trungthu': Festival.midAutumn,
    'midautumn': Festival.midAutumn,
    'noel': Festival.christmas,
    'christmas': Festival.christmas,
    '304': Festival.reunification,
    '29': Festival.nationalDay,
    '83': Festival.womenDayMar,
    '2010': Festival.womenDayOct,
  };

  static String? _overrideFromUrl() {
    final base = Uri.base;
    final direct = base.queryParameters['festival'];
    if (direct != null) return direct;
    // Hash routing: tham số nằm sau "#/...?".
    final fragment = base.fragment;
    final i = fragment.indexOf('?');
    if (i < 0) return null;
    return Uri.splitQueryString(fragment.substring(i + 1))['festival'];
  }
}
