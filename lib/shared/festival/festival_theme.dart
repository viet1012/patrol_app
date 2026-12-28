import 'package:flutter/material.dart';

import 'package:chuphinh/shared/festival/vn_lunar_calendar.dart';

/// Các mùa lễ hội Việt Nam được trang trí trên UI.
///
/// Thứ tự = độ ưu tiên khi hai lễ trùng ngày (Tết trước).
/// Khoảng ngày của từng lễ: xem [FestivalTheme.festivalOn].
enum Festival {
  none,
  tet, // Tết Nguyên Đán
  midAutumn, // Trung Thu
  hungKings, // Giỗ Tổ Hùng Vương
  reunification, // 30/4 – 1/5
  nationalDay, // 2/9
  womenDayMar, // 8/3
  womenDayOct, // 20/10
  newYear, // Tết Dương lịch
  christmas, // Giáng Sinh
}

/// Hoạ tiết chuyển động tương ứng từng lễ.
enum FestivalMotif { none, blossom, lantern, snow, sparkle, star, petal }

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

  /// Đọc 1 lần khi mở app: URL có thể đổi khi chuyển trang.
  static final String? _override = _overrideFromUrl();

  static DateTime? _cachedDay;
  static FestivalTheme? _cached;

  /// Theme hôm nay, tự tính lại khi sang ngày mới. Web cho phép ép lễ bằng
  /// `?festival=tet` (xem [_aliases]) hoặc tắt bằng `?festival=off`.
  static FestivalTheme get current {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final cached = _cached;
    if (cached != null && today == _cachedDay) return cached;

    _cachedDay = today;
    final next = FestivalTheme.resolve(today, override: _override);
    // Cùng một lễ thì giữ instance cũ để UI không phải dựng lại.
    if (cached != null &&
        cached.festival == next.festival &&
        cached.year == next.year) {
      return cached;
    }
    return _cached = next;
  }

  factory FestivalTheme.resolve(DateTime now, {String? override}) {
    final today = DateTime(now.year, now.month, now.day);

    if (override != null) {
      final forced = _aliases[override.trim().toLowerCase()];
      if (forced != null) {
        return FestivalTheme.of(forced, _yearFor(forced, today));
      }
    }

    final festival = festivalOn(today);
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
      case Festival.hungKings:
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
      case Festival.hungKings:
        return ja ? 'フン王の命日 · 旧暦3月10日' : 'Giỗ Tổ Hùng Vương · Mùng 10 Tháng Ba';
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

  /// Lễ của ngày [date] theo lịch (không áp override trên URL).
  static Festival festivalOn(DateTime date) {
    final lunar = VnLunarCalendar.fromSolar(date);
    for (final f in Festival.values) {
      if (_match(f, date, lunar)) return f;
    }
    return Festival.none;
  }

  /// Khoảng hiển thị từng lễ, tính cả 2 đầu. AL = âm lịch.
  static bool _match(Festival f, DateTime d, LunarDate l) => switch (f) {
    Festival.none => false,
    // 23 tháng Chạp (ông Công ông Táo) -> mùng 10 tháng Giêng AL.
    Festival.tet =>
      !l.leap &&
          ((l.month == 12 && l.day >= 23) || (l.month == 1 && l.day <= 10)),
    Festival.midAutumn => !l.leap && l.month == 8 && l.day >= 10 && l.day <= 15,
    Festival.hungKings => !l.leap && l.month == 3 && l.day >= 9 && l.day <= 10,
    Festival.reunification => _inSolar(d, (4, 28), (5, 1)),
    Festival.nationalDay => _inSolar(d, (8, 31), (9, 2)),
    Festival.womenDayMar => _inSolar(d, (3, 7), (3, 8)),
    Festival.womenDayOct => _inSolar(d, (10, 19), (10, 20)),
    Festival.newYear => _inSolar(d, (12, 28), (1, 3)),
    Festival.christmas => _inSolar(d, (12, 1), (12, 27)),
  };

  /// [from], [to] là (tháng, ngày); cho phép vắt qua năm mới (28/12 -> 3/1).
  static bool _inSolar(DateTime d, (int, int) from, (int, int) to) {
    final v = d.month * 100 + d.day;
    final a = from.$1 * 100 + from.$2;
    final b = to.$1 * 100 + to.$2;
    return a <= b ? v >= a && v <= b : v >= a || v <= b;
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
    'gioto': Festival.hungKings,
    'hungkings': Festival.hungKings,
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
