import 'package:flutter/material.dart';

/// Icon + text content for a [PopupMenuItem]. [color] tints both, e.g. for a
/// destructive action.
class MenuItemLabel extends StatelessWidget {
  const MenuItemLabel({
    required this.icon,
    required this.label,
    super.key,
    this.color,
  });

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
