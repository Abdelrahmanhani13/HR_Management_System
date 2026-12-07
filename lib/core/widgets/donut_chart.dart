import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hr_management/core/theme/app_colors.dart';

/// One slice of a [DonutChart].
class DonutSegment {
  const DonutSegment({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;
}

/// Dependency-free donut chart. Only draws what it is given; with a zero
/// total it shows an empty ring, never invented data.
///
/// [centerValue] / [centerLabel] sit in the hole. The widget carries a single
/// semantic label built from the segments, so screen readers do not read the
/// painted ring.
class DonutChart extends StatelessWidget {
  const DonutChart({
    required this.segments,
    super.key,
    this.size = 160,
    this.thickness = 18,
    this.centerValue,
    this.centerLabel,
    this.semanticLabel,
  });

  final List<DonutSegment> segments;
  final double size;
  final double thickness;
  final String? centerValue;
  final String? centerLabel;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(size),
                painter: _DonutPainter(segments, thickness),
              ),
              if (centerValue != null)
                Padding(
                  padding: EdgeInsets.all(thickness + 8),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          centerValue!,
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                          ),
                        ),
                        if (centerLabel != null)
                          Text(
                            centerLabel!,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments, this.thickness);

  final List<DonutSegment> segments;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      thickness / 2,
      thickness / 2,
      size.width - thickness,
      size.height - thickness,
    );
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..color = AppColors.surfaceMuted;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);

    final total = segments.fold<int>(0, (sum, s) => sum + s.value);
    if (total <= 0) return;

    // A small gap between slices, but only when there is more than one.
    final visible = segments.where((s) => s.value > 0).toList();
    final gap = visible.length > 1 ? 0.06 : 0.0;
    var start = -math.pi / 2;
    for (final segment in visible) {
      final sweep = (segment.value / total) * math.pi * 2;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.butt
        ..color = segment.color;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(sweep - gap, 0.001),
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.thickness != thickness || !_same(old.segments, segments);

  static bool _same(List<DonutSegment> a, List<DonutSegment> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].value != b[i].value || a[i].color != b[i].color) return false;
    }
    return true;
  }
}
