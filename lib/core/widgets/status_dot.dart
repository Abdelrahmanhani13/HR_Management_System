import 'package:flutter/material.dart';
import 'package:hr_management/core/theme/app_colors.dart';

/// Green circle when [active], red circle otherwise.
class StatusDot extends StatelessWidget {
  const StatusDot({
    required this.active,
    super.key,
    this.size = 12,
    this.showLabel = false,
  });

  final bool active;
  final double size;

  /// Also prints "نشط" / "غير نشط" next to the circle.
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.activeDot : AppColors.inactiveDot;
    final label = active ? 'نشط' : 'غير نشط';
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 6),
        ],
      ),
    );
    return Semantics(
      label: label,
      child: Tooltip(
        message: label,
        child: showLabel
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  dot,
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            : dot,
      ),
    );
  }
}
