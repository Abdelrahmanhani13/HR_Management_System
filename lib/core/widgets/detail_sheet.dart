import 'package:flutter/material.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/widgets/avatar_initials.dart';

/// One label / value line in [showDetailSheet].
class SheetEntry {
  const SheetEntry(this.label, this.value);

  final String label;
  final Widget value;
}

/// Bottom sheet with the full details of a table row. Used by the compact
/// (phone) tables, which only show the key columns.
Future<void> showDetailSheet(
  BuildContext context, {
  required String title,
  required List<SheetEntry> entries,
  String? subtitle,
  String? imageUrl,
  Widget? trailing,
  List<Widget> actions = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final textTheme = Theme.of(sheetContext).textTheme;
      final scheme = Theme.of(sheetContext).colorScheme;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AvatarInitials(name: title, size: 44, imageUrl: imageUrl),
                const SizedBox(width: AppSpacing.sm + 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            const Divider(),
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        e.label,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    DefaultTextStyle.merge(
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      child: e.value,
                    ),
                  ],
                ),
              ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              ...actions,
            ],
          ],
        ),
      );
    },
  );
}
