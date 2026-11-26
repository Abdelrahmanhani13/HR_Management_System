import 'package:flutter/material.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/widgets/app_table.dart';
import 'package:hr_management/core/widgets/avatar_initials.dart';
import 'package:hr_management/core/widgets/status_dot.dart';
import 'package:hr_management/features/employees/domain/entities/employee.dart';

/// Employees as a table. The last column is a green / red activity circle.
class EmployeesTable extends StatelessWidget {
  const EmployeesTable({
    required this.employees,
    required this.onOpen,
    super.key,
  });

  final List<Employee> employees;
  final ValueChanged<Employee> onOpen;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final muted = textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);

    return LayoutBuilder(
      builder: (context, constraints) {
        // Phones: only the key columns, no horizontal scrolling.
        if (constraints.maxWidth < 640) {
          return AppTable(
            minWidth: 0,
            onRowTap: (i) => onOpen(employees[i]),
            columns: const [
              AppTableColumn('الموظف', flex: 5),
              AppTableColumn('الحالة', flex: 3),
              AppTableColumn('', width: 36),
            ],
            rows: [
              for (final e in employees)
                [
                  Row(
                    children: [
                      AvatarInitials(name: e.fullName, size: 34),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          e.fullName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  StatusDot(active: e.isActive, showLabel: true),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
            ],
          );
        }
        return _fullTable(muted, textTheme, scheme);
      },
    );
  }

  Widget _fullTable(
    TextStyle? muted,
    TextTheme textTheme,
    ColorScheme scheme,
  ) {
    return AppTable(
      minWidth: 820,
      onRowTap: (i) => onOpen(employees[i]),
      columns: const [
        AppTableColumn('الموظف', flex: 4),
        AppTableColumn('القسم', flex: 3),
        AppTableColumn('الهاتف', flex: 3),
        AppTableColumn('الدوام', flex: 3),
        AppTableColumn('الحالة', flex: 2),
        AppTableColumn('', width: 36),
      ],
      rows: [
        for (final e in employees)
          [
            Row(
              children: [
                AvatarInitials(name: e.fullName, size: 34),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    e.fullName,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Text(e.departmentName ?? 'بدون قسم', style: muted),
            Text(e.phone, style: muted, textDirection: TextDirection.ltr),
            Text(
              '${AppFormat.time(e.checkInTime)} - ${AppFormat.time(e.checkOutTime)}',
              style: muted,
              textDirection: TextDirection.ltr,
            ),
            StatusDot(active: e.isActive, showLabel: true),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
      ],
    );
  }
}
