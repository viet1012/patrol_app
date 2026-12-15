import 'package:chuphinh/shared/animations/ambient_loop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Probe extends StatefulWidget {
  final ValueChanged<int> onTicks;

  const _Probe({required this.onTicks});

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> with AmbientLoopStateMixin {
  late final AmbientLoop _loop = ambientLoop(const Duration(seconds: 1));
  int _ticks = 0;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _loop,
    builder: (_, __) {
      widget.onTicks(_ticks++);
      return const SizedBox();
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('mixin: dừng khi TickerMode tắt, không rò timer khi dispose', (
    tester,
  ) async {
    var builds = 0;
    Widget app(bool enabled) => TickerMode(
      enabled: enabled,
      child: _Probe(onTicks: (n) => builds = n + 1),
    );

    await tester.pumpWidget(app(false));
    final first = builds;
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(builds, first);

    await tester.pumpWidget(app(true));
    final resumed = builds;
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(builds, greaterThan(resumed));

    // Gỡ widget: timer phải bị huỷ (testWidgets báo lỗi nếu còn timer treo).
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('mixin: dừng khi có dialog phủ lên route', (tester) async {
    var builds = 0;
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: navKey,
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            PageRouteBuilder<T>(pageBuilder: (c, _, __) => builder(c)),
        home: _Probe(onTicks: (n) => builds = n + 1),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(builds, greaterThan(1));

    navKey.currentState!.push(
      RawDialogRoute<void>(pageBuilder: (_, __, ___) => const SizedBox()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final covered = builds;
    await tester.pump(const Duration(milliseconds: 300));
    expect(builds, covered);

    navKey.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final reopened = builds;
    await tester.pump(const Duration(milliseconds: 200));
    expect(builds, greaterThan(reopened));

    await tester.pumpWidget(const SizedBox());
  });

  const wait = Duration(milliseconds: 150);

  test('chỉ chạy khi có listener', () async {
    final loop = AmbientLoop(const Duration(milliseconds: 500));
    var ticks = 0;
    void listener() => ticks++;

    await Future<void>.delayed(wait);
    expect(ticks, 0);

    loop.addListener(listener);
    await Future<void>.delayed(wait);
    expect(ticks, greaterThan(0));

    loop.removeListener(listener);
    final stopped = ticks;
    await Future<void>.delayed(wait);
    expect(ticks, stopped);

    loop.dispose();
  });

  test('enabled = false thì đứng yên', () async {
    final loop = AmbientLoop(const Duration(milliseconds: 500))
      ..enabled = false;
    var ticks = 0;
    loop.addListener(() => ticks++);

    await Future<void>.delayed(wait);
    expect(ticks, 0);

    loop.enabled = true;
    await Future<void>.delayed(wait);
    expect(ticks, greaterThan(0));

    loop.dispose();
  });

  test('giá trị nằm trong 0..1, reverse quay đầu', () async {
    final loop = AmbientLoop(const Duration(milliseconds: 60), reverse: true);
    final values = <double>[];
    loop.addListener(() => values.add(loop.value));

    await Future<void>.delayed(const Duration(milliseconds: 400));
    loop.dispose();

    expect(values, isNotEmpty);
    expect(values.every((v) => v >= 0 && v <= 1), isTrue);
    // Có cả đoạn tăng lẫn đoạn giảm.
    var up = false, down = false;
    for (var i = 1; i < values.length; i++) {
      if (values[i] > values[i - 1]) up = true;
      if (values[i] < values[i - 1]) down = true;
    }
    expect(up && down, isTrue);
  });

  test('seconds tăng dần từ offset', () async {
    final clock = AmbientLoop.seconds(offset: 37);
    expect(clock.value, 37);
    clock.addListener(() {});
    await Future<void>.delayed(wait);
    expect(clock.value, greaterThan(37));
    clock.dispose();
  });
}
