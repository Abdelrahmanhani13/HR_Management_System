import 'package:flutter/material.dart';
import 'package:hr_management/core/theme/app_colors.dart';
import 'package:hr_management/core/theme/app_spacing.dart';

class AppTableColumn {
  const AppTableColumn(this.label, {this.flex = 1, this.width});

  final String label;

  /// Share of the free width (ignored when [width] is set).
  final int flex;

  /// Fixed width, e.g. for an actions column.
  final double? width;
}

/// Bordered table that matches [AppCard]. Scrolls horizontally when the
/// screen is narrower than [minWidth].
class AppTable extends StatelessWidget {
  const AppTable({
    required this.columns,
    required this.rows,
    super.key,
    this.minWidth = 760,
    this.onRowTap,
  });

  final List<AppTableColumn> columns;

  /// One list of cells per row, in column order.
  final List<List<Widget>> rows;
  final double minWidth;
  final ValueChanged<int>? onRowTap;

  Widget _cell(AppTableColumn column, Widget child) {
    final padded = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Align(alignment: AlignmentDirectional.centerStart, child: child),
    );
    return column.width != null
        ? SizedBox(width: column.width, child: padded)
        : Expanded(flex: column.flex, child: padded);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(AppRadius.md);

    final header = Container(
      color: AppColors.surfaceMuted,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          for (final c in columns)
            _cell(
              c,
              Text(
                c.label,
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
            ),
        ],
      ),
    );

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        header,
        for (var i = 0; i < rows.length; i++) ...[
          const Divider(height: 1),
          InkWell(
            onTap: onRowTap == null ? null : () => onRowTap!(i),
            hoverColor: AppColors.hover.withValues(alpha: 0.6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    for (var c = 0; c < columns.length; c++)
                      _cell(columns[c], rows[i][c]),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: radius,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.65)),
        boxShadow: AppShadows.soft,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= minWidth) return body;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(width: minWidth, child: body),
              );
            },
          ),
        ),
      ),
    );
  }
}
