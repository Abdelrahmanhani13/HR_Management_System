import 'package:flutter/material.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/widgets/detail_sheet.dart';
import 'package:hr_management/core/widgets/app_table.dart';
import 'package:hr_management/core/widgets/avatar_initials.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_row.dart';

/// Attendance as a table: present, late and absent employees.
class AttendanceTable extends StatelessWidget {
  const AttendanceTable({required this.rows, super.key, this.onEdit});

  final List<AttendanceRow> rows;
  final ValueChanged<AttendanceRow>? onEdit;

  static const _dash = Text('—');

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 640
          ? _compactTable(context)
          : _fullTable(context),
    );
  }

  static StatusChip _shortStatus(AttendanceRow row) => switch (row.status) {
    AttendanceDayStatus.absent => const StatusChip(
      label: 'غائب',
      tone: StatusTone.danger,
    ),
    AttendanceDayStatus.late => const StatusChip(
      label: 'متأخر',
      tone: StatusTone.warning,
    ),
    AttendanceDayStatus.onTime => const StatusChip(
      label: 'حاضر',
      tone: StatusTone.success,
    ),
  };

  /// Phones: name, check-in and status. Tapping a row shows the rest.
  Widget _compactTable(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppTable(
      minWidth: 0,
      onRowTap: (i) => _showDetails(context, rows[i]),
      columns: const [
        AppTableColumn('الموظف', flex: 4),
        AppTableColumn('الحضور', flex: 3),
        AppTableColumn('الحالة', flex: 3),
      ],
      rows: [
        for (final row in rows)
          [
            Text(
              row.employeeName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            row.record == null
                ? _dash
                : Text(
                    AppFormat.time(row.record!.checkIn),
                    textDirection: TextDirection.ltr,
                  ),
            _shortStatus(row),
          ],
      ],
    );
  }

  void _showDetails(BuildContext context, AttendanceRow row) {
    final record = row.record;
    showDetailSheet(
      context,
      title: row.employeeName,
      subtitle: AppFormat.date(row.date),
      entries: [
        SheetEntry('الحالة', _StatusCell(row: row)),
        SheetEntry(
          'الحضور',
          record == null
              ? _dash
              : Text(
                  AppFormat.time(record.checkIn),
                  textDirection: TextDirection.ltr,
                ),
        ),
        SheetEntry(
          'الانصراف',
          record?.checkOut == null
              ? _dash
              : Text(
                  AppFormat.time(record!.checkOut!),
                  textDirection: TextDirection.ltr,
                ),
        ),
        SheetEntry(
          'مدة العمل',
          record?.workedDuration == null
              ? _dash
              : Text(AppFormat.duration(record!.workedDuration!)),
        ),
      ],
      actions: [
        if (onEdit != null && record != null)
          Builder(
            builder: (sheetContext) => OutlinedButton.icon(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                onEdit!(row);
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('تعديل سجل الحضور'),
            ),
          ),
      ],
    );
  }

  Widget _fullTable(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    Widget ltr(String text) => Text(text, textDirection: TextDirection.ltr);

    return AppTable(
      minWidth: 900,
      columns: const [
        AppTableColumn('الموظف', flex: 4),
        AppTableColumn('التاريخ', flex: 3),
        AppTableColumn('الحضور', flex: 2),
        AppTableColumn('الانصراف', flex: 2),
        AppTableColumn('مدة العمل', flex: 2),
        AppTableColumn('الحالة', flex: 4),
        AppTableColumn('', width: 56),
      ],
      rows: [
        for (final row in rows)
          [
            Row(
              children: [
                AvatarInitials(name: row.employeeName, size: 34),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    row.employeeName,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              AppFormat.date(row.date),
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            row.record == null ? _dash : ltr(AppFormat.time(row.record!.checkIn)),
            row.record?.checkOut == null
                ? _dash
                : ltr(AppFormat.time(row.record!.checkOut!)),
            row.record?.workedDuration == null
                ? _dash
                : Text(AppFormat.duration(row.record!.workedDuration!)),
            _StatusCell(row: row),
            if (onEdit != null && row.record != null)
              IconButton(
                tooltip: 'تعديل سجل الحضور',
                onPressed: () => onEdit!(row),
                icon: const Icon(Icons.edit_outlined),
              )
            else
              const SizedBox.shrink(),
          ],
      ],
    );
  }
}

class _StatusCell extends StatelessWidget {
  const _StatusCell({required this.row});

  final AttendanceRow row;

  @override
  Widget build(BuildContext context) {
    final record = row.record;
    if (record == null) {
      return const StatusChip(
        label: 'غائب',
        tone: StatusTone.danger,
        icon: Icons.person_off_outlined,
      );
    }
    final lateMinutes = row.lateMinutes;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        switch (row.status) {
          AttendanceDayStatus.late => StatusChip(
            label: lateMinutes == null
                ? 'متأخر'
                : 'متأخر ${AppFormat.lateDuration(lateMinutes)}',
            tone: StatusTone.warning,
            icon: Icons.schedule,
          ),
          _ => const StatusChip(
            label: 'حاضر',
            tone: StatusTone.success,
            icon: Icons.check_circle_outline,
          ),
        },
        if (!record.isCheckedOut)
          const StatusChip(label: 'جارٍ', tone: StatusTone.info),
        if (record.isEarlyDeparture)
          const StatusChip(label: 'انصراف مبكر', tone: StatusTone.warning),
      ],
    );
  }
}
