import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Nhịp chung cho mọi animation trang trí lặp vô hạn (radar, hạt lễ hội,
/// vệt sáng, mũi tên CTA...).
///
/// Flutter Web rasterize lại TOÀN BỘ màn hình ở mỗi frame (không có raster
/// cache); RepaintBoundary chỉ tiết kiệm bước ghi lệnh vẽ. Vì vậy chỉ một
/// `AnimationController.repeat()` nhỏ cũng buộc cả màn vẽ lại 60 lần/giây,
/// và controller vẫn xin frame kể cả khi không còn ai lắng nghe.
///
/// Ở đây mọi vòng lặp trang trí dùng chung 1 Timer ~30fps: cả màn chỉ vẽ lại
/// ~30 lần/giây, và chỉ khi có ít nhất 1 [AmbientLoop] đang được lắng nghe
/// (đang hiển thị). Animation do người dùng kích hoạt (mở card, chuyển trang,
/// cuộn) vẫn chạy 60fps như bình thường.
abstract final class AmbientClock {
  static const interval = Duration(milliseconds: 33);

  static final Stopwatch _watch = Stopwatch()..start();
  static final List<VoidCallback> _listeners = [];
  static Timer? _timer;
  static AppLifecycleListener? _lifecycle;
  static bool _resumed = true;

  /// Số giây kể từ khi app khởi động.
  static double get seconds => _watch.elapsedMicroseconds / 1e6;

  static void _add(VoidCallback listener) {
    _listeners.add(listener);
    _sync();
  }

  static void _remove(VoidCallback listener) {
    _listeners.remove(listener);
    _sync();
  }

  static void _sync() {
    // Tab bị ẩn / app nền: dừng hẳn timer.
    _lifecycle ??= AppLifecycleListener(
      onStateChange: (state) {
        _resumed = state == AppLifecycleState.resumed;
        _sync();
      },
    );

    final run = _resumed && _listeners.isNotEmpty;
    if (run) {
      _timer ??= Timer.periodic(interval, _tick);
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  static void _tick(Timer _) {
    for (final listener in List.of(_listeners)) {
      listener();
    }
  }
}

/// [Animation] lặp vô hạn chạy theo [AmbientClock] (~30fps), thay cho
/// `AnimationController(...)..repeat()` ở animation trang trí.
///
/// Lười: chỉ chạy khi [enabled] và có listener (AnimatedBuilder, CustomPainter
/// `repaint:`...). Widget không còn hiển thị -> listener bị gỡ -> tự dừng,
/// không xin frame. Mọi vòng lặp cùng [duration] chạy đồng pha.
class AmbientLoop extends Animation<double>
    with
        AnimationLazyListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  /// Giống `AnimationController(duration: duration)..repeat(reverse: reverse)`:
  /// 0 -> 1 trong [duration]; [reverse] thì quay lại 1 -> 0 trong [duration].
  AmbientLoop(Duration duration, {bool reverse = false})
    : _map = _loopMapper(duration, reverse) {
    _value = _map(0);
  }

  /// Giá trị = [offset] + số giây trôi qua (cho painter tự tính chuyển động).
  AmbientLoop.seconds({double offset = 0}) : _map = ((s) => offset + s) {
    _value = _map(0);
  }

  static double Function(double) _loopMapper(Duration duration, bool reverse) {
    final period = duration.inMicroseconds / 1e6;
    assert(period > 0);
    return (s) {
      if (!reverse) return (s / period) % 1.0;
      final t = (s / (period * 2)) % 1.0;
      return t < .5 ? t * 2 : 2 - t * 2;
    };
  }

  final double Function(double seconds) _map;
  late double _value;
  bool _enabled = true;
  bool _attached = false;

  /// false: đứng yên ở giá trị hiện tại (tắt animation, route bị che...).
  bool get enabled => _enabled;
  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    _sync();
  }

  @override
  double get value => _value;

  @override
  AnimationStatus get status => AnimationStatus.forward;

  // Không dùng `isListening`: mixin gọi didStartListening TRƯỚC khi tăng bộ
  // đếm listener, nên lúc đó isListening vẫn false.
  bool _listening = false;

  @override
  void didStartListening() {
    _listening = true;
    _sync();
  }

  @override
  void didStopListening() {
    _listening = false;
    _sync();
  }

  void _sync() {
    final attach = _enabled && _listening;
    if (attach == _attached) return;
    _attached = attach;
    if (attach) {
      _value = _map(AmbientClock.seconds);
      AmbientClock._add(_tick);
    } else {
      AmbientClock._remove(_tick);
    }
  }

  void _tick() {
    _value = _map(AmbientClock.seconds);
    notifyListeners();
  }

  void dispose() {
    if (_attached) AmbientClock._remove(_tick);
    _attached = false;
    _enabled = false;
    clearListeners();
    clearStatusListeners();
  }
}

/// Quản lý [AmbientLoop] của một State, tự dispose. Tự dừng khi:
/// - route bị che hẳn ([TickerMode] tắt);
/// - route không còn là route trên cùng: đang mở dialog / bottom sheet /
///   dropdown hoặc đang chuyển trang. Nền đã bị phủ barrier nên đứng yên
///   không ảnh hưởng UI, còn main thread rảnh cho dialog (vd. quét QR bằng
///   camera) và blur của dialog không phải tính lại mỗi frame;
/// - hệ thống bật "giảm chuyển động".
mixin AmbientLoopStateMixin<T extends StatefulWidget> on State<T> {
  final List<AmbientLoop> _ambientLoops = [];
  ValueListenable<bool>? _tickerMode;
  bool _reduceMotion = false;
  bool _routeCurrent = true;

  bool get _ambientEnabled =>
      (_tickerMode?.value ?? true) && _routeCurrent && !_reduceMotion;

  /// Tạo vòng lặp gắn với vòng đời State này.
  AmbientLoop ambientLoop(Duration duration, {bool reverse = false}) =>
      _register(AmbientLoop(duration, reverse: reverse));

  /// Đồng hồ giây (xem [AmbientLoop.seconds]) gắn với vòng đời State này.
  AmbientLoop ambientSeconds({double offset = 0}) =>
      _register(AmbientLoop.seconds(offset: offset));

  AmbientLoop _register(AmbientLoop loop) {
    loop.enabled = _ambientEnabled;
    _ambientLoops.add(loop);
    return loop;
  }

  void _syncAmbientLoops() {
    final enabled = _ambientEnabled;
    for (final loop in _ambientLoops) {
      loop.enabled = enabled;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final notifier = TickerMode.getNotifier(context);
    if (!identical(notifier, _tickerMode)) {
      _tickerMode?.removeListener(_syncAmbientLoops);
      _tickerMode = notifier..addListener(_syncAmbientLoops);
    }
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // Không nằm trong route nào (null) thì coi như đang hiển thị.
    _routeCurrent = ModalRoute.isCurrentOf(context) ?? true;
    _syncAmbientLoops();
  }

  @override
  void dispose() {
    _tickerMode?.removeListener(_syncAmbientLoops);
    for (final loop in _ambientLoops) {
      loop.dispose();
    }
    _ambientLoops.clear();
    super.dispose();
  }
}
