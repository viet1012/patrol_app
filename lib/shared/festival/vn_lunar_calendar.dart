import 'dart:math' as math;

/// Ngày âm lịch Việt Nam.
typedef LunarDate = ({int day, int month, int year, bool leap});

/// Đổi dương lịch -> âm lịch Việt Nam (múi giờ GMT+7), theo thuật toán của
/// Hồ Ngọc Đức. Không cần bảng ngày nên không bị "hết hạn".
abstract final class VnLunarCalendar {
  static const double _tz = 7 / 24;
  static const double _synodicMonth = 29.530588853;
  static const double _newMoonEpoch = 2415021.076998695;

  static LunarDate fromSolar(DateTime date) {
    final dayNumber = _julianDay(date.day, date.month, date.year);
    final k = ((dayNumber - _newMoonEpoch) / _synodicMonth).floor();

    var monthStart = _newMoonDay(k + 1);
    if (monthStart > dayNumber) monthStart = _newMoonDay(k);

    // a11, b11: mùng 1 của hai tháng 11 âm kẹp quanh ngày đang xét.
    var a11 = _lunarMonth11(date.year);
    var b11 = a11;
    int year;
    if (a11 >= monthStart) {
      year = date.year;
      a11 = _lunarMonth11(date.year - 1);
    } else {
      year = date.year + 1;
      b11 = _lunarMonth11(date.year + 1);
    }

    final diff = (monthStart - a11) ~/ 29;
    var month = diff + 11;
    var leap = false;
    if (b11 - a11 > 365) {
      final leapDiff = _leapMonthOffset(a11);
      if (diff >= leapDiff) {
        month = diff + 10;
        leap = diff == leapDiff;
      }
    }
    if (month > 12) month -= 12;
    if (month >= 11 && diff < 4) year -= 1;

    return (
      day: dayNumber - monthStart + 1,
      month: month,
      year: year,
      leap: leap,
    );
  }

  static int _julianDay(int d, int m, int y) {
    final a = (14 - m) ~/ 12;
    final yy = y + 4800 - a;
    final mm = m + 12 * a - 3;
    return d +
        (153 * mm + 2) ~/ 5 +
        365 * yy +
        yy ~/ 4 -
        yy ~/ 100 +
        yy ~/ 400 -
        32045;
  }

  static double _sinDeg(double deg) => math.sin(deg * math.pi / 180);

  /// Ngày Julius (giờ VN) của điểm sóc thứ [k] tính từ 1/1/1900.
  static int _newMoonDay(int k) {
    final t = k / 1236.85;
    final t2 = t * t;
    final t3 = t2 * t;

    final mean =
        2415020.75933 +
        29.53058868 * k +
        0.0001178 * t2 -
        0.000000155 * t3 +
        0.00033 * _sinDeg(166.56 + 132.87 * t - 0.009173 * t2);

    // Cận điểm Mặt Trời, cận điểm Mặt Trăng, vĩ độ Mặt Trăng.
    final m = 359.2242 + 29.10535608 * k - 0.0000333 * t2 - 0.00000347 * t3;
    final mp = 306.0253 + 385.81691806 * k + 0.0107306 * t2 + 0.00001236 * t3;
    final f = 21.2964 + 390.67050646 * k - 0.0016528 * t2 - 0.00000239 * t3;

    final correction =
        (0.1734 - 0.000393 * t) * _sinDeg(m) +
        0.0021 * _sinDeg(2 * m) -
        0.4068 * _sinDeg(mp) +
        0.0161 * _sinDeg(2 * mp) -
        0.0004 * _sinDeg(3 * mp) +
        0.0104 * _sinDeg(2 * f) -
        0.0051 * _sinDeg(m + mp) -
        0.0074 * _sinDeg(m - mp) +
        0.0004 * _sinDeg(2 * f + m) -
        0.0004 * _sinDeg(2 * f - m) -
        0.0006 * _sinDeg(2 * f + mp) +
        0.0010 * _sinDeg(2 * f - mp) +
        0.0005 * _sinDeg(2 * mp + m);

    final deltaT = -0.000278 + 0.000265 * t + 0.000262 * t2;
    return (mean + correction - deltaT + 0.5 + _tz).floor();
  }

  /// Cung hoàng đạo (0..11) của Mặt Trời lúc 0h ngày [jdn] giờ VN.
  static int _sunSector(int jdn) {
    final t = (jdn - 2451545.5 - _tz) / 36525;
    final t2 = t * t;
    final m =
        357.52910 + 35999.05030 * t - 0.0001559 * t2 - 0.00000048 * t * t2;
    final l0 = 280.46645 + 36000.76983 * t + 0.0003032 * t2;
    final dl =
        (1.914600 - 0.004817 * t - 0.000014 * t2) * _sinDeg(m) +
        (0.019993 - 0.000101 * t) * _sinDeg(2 * m) +
        0.000290 * _sinDeg(3 * m);
    return ((l0 + dl) % 360) ~/ 30;
  }

  /// Mùng 1 tháng 11 âm (tháng chứa Đông chí) của năm [year].
  static int _lunarMonth11(int year) {
    final off = _julianDay(31, 12, year) - 2415021;
    final k = (off / _synodicMonth).floor();
    final start = _newMoonDay(k);
    return _sunSector(start) >= 9 ? _newMoonDay(k - 1) : start;
  }

  /// Vị trí tháng nhuận (tháng không có trung khí) sau tháng 11 [a11].
  static int _leapMonthOffset(int a11) {
    final k = ((a11 - _newMoonEpoch) / _synodicMonth + 0.5).floor();
    var i = 1;
    var arc = _sunSector(_newMoonDay(k + i));
    int last;
    do {
      last = arc;
      i++;
      arc = _sunSector(_newMoonDay(k + i));
    } while (arc != last && i < 14);
    return i - 1;
  }
}
