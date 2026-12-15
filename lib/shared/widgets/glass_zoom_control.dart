import 'package:flutter/material.dart';

class GlassZoomControl extends StatelessWidget {
  final double zoom;
  final double minZoom;
  final double maxZoom;
  final int divisions;
  final ValueChanged<double> onChanged;

  const GlassZoomControl({
    super.key,
    required this.zoom,
    required this.minZoom,
    required this.maxZoom,
    required this.onChanged,
    this.divisions = 20,
  });

  @override
  Widget build(BuildContext context) {
    // Không BackdropFilter: control nằm trên <video> camera (HtmlElementView)
    // nên blur không có tác dụng trên web mà vẫn tốn 1 lớp blur mỗi frame.
    return Container(
      width: 96,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "${zoom.toStringAsFixed(1)}x",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(
            height: 20,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
              ),
              child: Slider(
                value: zoom,
                min: minZoom,
                max: maxZoom,
                divisions: divisions,
                activeColor: Colors.white,
                inactiveColor: Colors.white24,
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
