import 'package:flutter/material.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/widgets/detail_sheet.dart';
import 'package:hr_management/core/widgets/app_table.dart';
import 'package:hr_management/core/widgets/avatar_initials.dart';
import 'package:hr_management/features/payroll/domain/entities/payroll_report_row.dart';

/// Payroll report as a table: one line per employee.
class PayrollTable extends StatelessWidget {
  const PayrollTable({required this.rows, super.key, this.onPrintSlip});

  final List<PayrollReportRow> rows;

  /// Prints the payslip PDF of one employee.
  final ValueChanged<PayrollReportRow>? onPrintSlip;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 640
          ? _compactTable(context)
          : _fullTable(context),
    );
  }

  /// Phones: employee and net salary. Tapping a row shows the breakdown.
  Widget _compactTable(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppTable(
      minWidth: 0,
      onRowTap: (i) => _showDetails(context, rows[i]),
      columns: const [
        AppTableColumn('الموظف', flex: 5),
        AppTableColumn('الصافي', flex: 3),
        AppTableColumn('', width: 36),
      ],
      rows: [
        for (final r in rows)
          [
            Text(
              r.fullName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              AppFormat.number(r.netSalary),
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
      ],
    );
  }

  void _showDetails(BuildContext context, PayrollReportRow r) {
    final scheme = Theme.of(context).colorScheme;
    SheetEntry entry(String label, num value, {TextStyle? style}) =>
        SheetEntry(label, Text(AppFormat.number(value), style: style));

    showDetailSheet(
      context,
      title: r.fullName,
      imageUrl: r.photoUrl,
      subtitle: r.departmentName ?? 'بدون قسم',
      entries: [
        entry('الأساسي', r.baseSalary),
        entry('أيام الحضور', r.presentDays),
        entry(
          'أيام الغياب',
          r.absentDays,
          style: r.absentDays > 0 ? TextStyle(color: scheme.error) : null,
        ),
        entry('ساعات إضافية', r.overtimeHours),
        entry('ساعات تأخير', r.lateHours),
        entry('مبلغ الإضافي', r.overtimeAmount),
        entry('خصم التأخير', r.lateDeduction),
        entry('خصم الغياب', r.absenceDeduction),
        entry(
          'الصافي',
          r.netSalary,
          style: TextStyle(
            color: scheme.primary,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
      ],
      actions: [
        if (onPrintSlip != null)
          Builder(
            builder: (sheetContext) => OutlinedButton.icon(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                onPrintSlip!(r);
              },
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('طباعة قسيمة الراتب'),
            ),
          ),
      ],
    );
  }

  Widget _fullTable(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    Text n(num v, [TextStyle? style]) =>
        Text(AppFormat.number(v), style: style ?? muted);

    return AppTable(
      minWidth: 1240,
      columns: const [
        AppTableColumn('الموظف', flex: 5),
        AppTableColumn('الأساسي', flex: 2),
        AppTableColumn('حضور', flex: 1),
        AppTableColumn('غياب', flex: 1),
        AppTableColumn('إضافي (س)', flex: 2),
        AppTableColumn('تأخير (س)', flex: 2),
        AppTableColumn('مبلغ الإضافي', flex: 2),
        AppTableColumn('خصم التأخير', flex: 2),
        AppTableColumn('خصم الغياب', flex: 2),
        AppTableColumn('الصافي', flex: 2),
        AppTableColumn('', width: 56),
      ],
      rows: [
        for (final r in rows)
          [
            Row(
              children: [
                AvatarInitials(
                  name: r.fullName,
                  size: 34,
                  imageUrl: r.photoUrl,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        r.departmentName ?? 'بدون قسم',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            n(r.baseSalary),
            n(r.presentDays),
            n(
              r.absentDays,
              muted?.copyWith(
                color: r.absentDays > 0 ? scheme.error : null,
                fontWeight: r.absentDays > 0 ? FontWeight.w700 : null,
              ),
            ),
            n(r.overtimeHours),
            n(r.lateHours),
            n(r.overtimeAmount),
            n(r.lateDeduction),
            n(r.absenceDeduction),
            n(
              r.netSalary,
              theme.textTheme.titleSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (onPrintSlip != null)
              IconButton(
                tooltip: 'طباعة قسيمة الراتب (PDF)',
                onPressed: () => onPrintSlip!(r),
                icon: const Icon(Icons.picture_as_pdf_outlined),
              )
            else
              const SizedBox.shrink(),
          ],
      ],
    );
  }
}
