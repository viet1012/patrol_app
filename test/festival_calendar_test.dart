import 'package:chuphinh/shared/festival/festival_theme.dart';
import 'package:chuphinh/shared/festival/vn_lunar_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Festival on(int y, int m, int d) =>
      FestivalTheme.festivalOn(DateTime(y, m, d));

  /// Kiểm tra lễ bật đúng trong [from]..[to] và tắt ngay ngoài 2 đầu.
  void expectWindow(Festival f, DateTime from, DateTime to) {
    DateTime shift(DateTime d, int days) =>
        DateTime(d.year, d.month, d.day + days);
    expect(FestivalTheme.festivalOn(shift(from, -1)), isNot(f));
    for (var d = from; !d.isAfter(to); d = shift(d, 1)) {
      expect(FestivalTheme.festivalOn(d), f, reason: '$d');
    }
    expect(FestivalTheme.festivalOn(shift(to, 1)), isNot(f));
  }

  test('mùng 1 Tết và rằm Trung Thu theo lịch Việt Nam', () {
    final tet = [
      DateTime(2025, 1, 29),
      DateTime(2026, 2, 17),
      DateTime(2027, 2, 6),
      DateTime(2028, 1, 26),
      DateTime(2029, 2, 13),
      // Việt Nam 2/2, Trung Quốc 3/2 (điểm sóc 23h07 giờ VN).
      DateTime(2030, 2, 2),
      DateTime(2031, 1, 23),
      DateTime(2032, 2, 11),
      DateTime(2033, 1, 31),
      DateTime(2034, 2, 19),
      DateTime(2035, 2, 8),
    ];
    for (final d in tet) {
      expect(VnLunarCalendar.fromSolar(d), (
        day: 1,
        month: 1,
        year: d.year,
        leap: false,
      ), reason: '$d');
    }

    final midAutumn = [
      DateTime(2025, 10, 6),
      DateTime(2026, 9, 25),
      DateTime(2027, 9, 15),
      DateTime(2028, 10, 3),
      DateTime(2029, 9, 22),
      DateTime(2030, 9, 12),
      DateTime(2031, 10, 1),
      DateTime(2032, 9, 19),
      DateTime(2033, 9, 8),
      // Việt Nam 26/9, Trung Quốc 27/9 (điểm sóc 23h14 giờ VN).
      DateTime(2034, 9, 26),
      DateTime(2035, 9, 16),
    ];
    for (final d in midAutumn) {
      expect(VnLunarCalendar.fromSolar(d), (
        day: 15,
        month: 8,
        year: d.year,
        leap: false,
      ), reason: '$d');
    }
  });

  test('tháng 6 nhuận năm 2025', () {
    expect(VnLunarCalendar.fromSolar(DateTime(2025, 7, 25)), (
      day: 1,
      month: 6,
      year: 2025,
      leap: true,
    ));
  });

  test('khoảng ngày của từng lễ', () {
    expectWindow(
      Festival.christmas,
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 27),
    );
    expectWindow(
      Festival.newYear,
      DateTime(2026, 12, 28),
      DateTime(2027, 1, 3),
    );
    expectWindow(Festival.tet, DateTime(2027, 1, 30), DateTime(2027, 2, 15));
    expectWindow(
      Festival.womenDayMar,
      DateTime(2027, 3, 7),
      DateTime(2027, 3, 8),
    );
    expectWindow(
      Festival.hungKings,
      DateTime(2027, 4, 15),
      DateTime(2027, 4, 16),
    );
    expectWindow(
      Festival.reunification,
      DateTime(2027, 4, 28),
      DateTime(2027, 5, 1),
    );
    expectWindow(
      Festival.nationalDay,
      DateTime(2027, 8, 31),
      DateTime(2027, 9, 2),
    );
    expectWindow(
      Festival.midAutumn,
      DateTime(2027, 9, 10),
      DateTime(2027, 9, 15),
    );
    expectWindow(
      Festival.womenDayOct,
      DateTime(2027, 10, 19),
      DateTime(2027, 10, 20),
    );
    expect(on(2027, 6, 15), Festival.none);
  });

  test('ép lễ bằng override', () {
    final day = DateTime(2027, 6, 15);
    expect(
      FestivalTheme.resolve(day, override: 'gioto').festival,
      Festival.hungKings,
    );
    expect(
      FestivalTheme.resolve(DateTime(2026, 12, 28), override: 'off').isActive,
      isFalse,
    );
  });
}
