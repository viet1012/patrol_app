import 'package:flutter/material.dart';

import 'package:chuphinh/shared/animations/ambient_loop.dart';

/// Mũi tên ">" nhún qua lại để gợi ý bấm. Chạy theo [AmbientClock] (~30fps),
/// mọi mũi tên trên màn cùng nhịp.
class CallToActionArrow extends StatefulWidget {
  final Color color;
  final bool active; // cho phép pause animation

  const CallToActionArrow({super.key, required this.color, this.active = true});

  @override
  State<CallToActionArrow> createState() => _CallToActionArrowState();
}

class _CallToActionArrowState extends State<CallToActionArrow>
    with AmbientLoopStateMixin {
  late final AmbientLoop _loop = ambientLoop(
    const Duration(milliseconds: 1200),
    reverse: true,
  );

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      Icons.arrow_forward_ios_rounded,
      color: widget.color,
      size: 26,
    );
    if (!widget.active) return icon;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _loop,
        child: icon,
        builder: (_, child) => Transform.translate(
          offset: Offset(Curves.easeOutCubic.transform(_loop.value) * 10, 0),
          child: child,
        ),
      ),
    );
  }
}
