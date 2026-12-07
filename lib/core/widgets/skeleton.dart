import 'package:flutter/material.dart';
import 'package:hr_management/core/theme/app_colors.dart';
import 'package:hr_management/core/theme/app_spacing.dart';

/// Placeholder block shown while content loads. Pulses gently, and stays
/// still when the system asks to reduce motion.
class Skeleton extends StatefulWidget {
  const Skeleton({
    super.key,
    this.width,
    this.height = 16,
    this.radius = AppRadius.sm,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Widget block(Color color) => Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    );

    // Purely decorative: hidden from screen readers.
    return ExcludeSemantics(
      child: reduceMotion
          ? block(AppColors.surfaceMuted)
          : AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => block(
                Color.lerp(
                  AppColors.surfaceMuted,
                  AppColors.border,
                  _controller.value,
                )!,
              ),
            ),
    );
  }
}
