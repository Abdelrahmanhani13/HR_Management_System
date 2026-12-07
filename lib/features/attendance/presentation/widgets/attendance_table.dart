import 'package:flutter/material.dart';
import 'package:hr_management/core/theme/app_colors.dart';
import 'package:hr_management/core/utils/clock_time.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/widgets/detail_sheet.dart';
import 'package:hr_management/core/widgets/app_table.dart';
import 'package:hr_management/core/widgets/avatar_initials.dart';
import 'package:hr_management/core/widgets/menu_item_label.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_row.dart';

/// Attendance as a table: present, late and absent employees.
///
/// Rows without a record (absent, or today before the shift starts) can
/// register attendance in place: the check-in cell shows the employee's
/// scheduled time by default, editable, and the row's button saves it.
class AttendanceTable extends StatefulWidget {
  const AttendanceTable({
    required this.rows,
    super.key,
    this.onEdit,
    this.onRegister,
  });

  final List<AttendanceRow> rows;
  final ValueChanged<AttendanceRow>? onEdit;

  /// Registers attendance for [row] at the given time. Returns `true` on
  /// success; the caller reports failures.
  final Future<bool> Function(AttendanceRow row, ClockTime checkIn)? onRegister;

  @override
  State<AttendanceTable> createState() => _AttendanceTableState();
}

class _AttendanceTableState extends State<AttendanceTable> {
  /// Times the admin changed by hand, per row. Rows not in here use the
  /// employee's scheduled time.
  final Map<String, ClockTime> _chosen = {};
  final Set<String> _busy = {};

  List<AttendanceRow> get rows => widget.rows;
  ValueChanged<AttendanceRow>? get onEdit => widget.onEdit;

  static const _dash = Text('—');

  static String _key(AttendanceRow row) =>
      '${row.employeeId}|${AppFormat.sqlDate(row.date)}';

  ClockTime? _timeFor(AttendanceRow row) =>
      _chosen[_key(row)] ?? row.scheduledCheckIn;

  Future<void> _pickTime(AttendanceRow row) async {
    final current = _timeFor(row);
    final picked = await showTimePicker(
      context: context,
      initialEntryMode: TimePickerEntryMode.input,
      initialTime: current == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (picked == null || !mounted) return;
    setState(() => _chosen[_key(row)] = ClockTime(picked.hour, picked.minute));
  }

  Future<void> _register(AttendanceRow row) async {
    final register = widget.onRegister;
    final time = _timeFor(row);
    final key = _key(row);
    if (register == null || time == null || _busy.contains(key)) return;
    setState(() => _busy.add(key));
    final ok = await register(row, time);
    if (!mounted) return;
    setState(() {
      _busy.remove(key);
      if (ok) _chosen.remove(key);
    });
  }

  /// Editable check-in time for a row without a record.
  Widget _timeCell(AttendanceRow row) {
    final time = _timeFor(row);
    final busy = _busy.contains(_key(row));
    return Tooltip(
      message: 'تعديل وقت الحضور الفعلي',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: busy ? null : () => _pickTime(row),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time == null ? 'حدد الوقت' : AppFormat.time(time),
                  textDirection: TextDirection.ltr,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.edit_outlined,
                  size: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _registerButton(AttendanceRow row, {required bool compact}) {
    final busy = _busy.contains(_key(row));
    final enabled = _timeFor(row) != null && widget.onRegister != null;
    return _RegisterButton(
      compact: compact,
      busy: busy,
      onPressed: enabled ? () => _register(row) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 640
          ? _compactTable(context)
          : _fullTable(context),
    );
  }

  static StatusChip _shortStatus(AttendanceRow row) => row.isPending
      ? const StatusChip(label: 'لم يسجّل', tone: StatusTone.neutral)
      : switch (row.status) {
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
        AppTableColumn('', width: 48),
      ],
      rows: [
        for (final row in rows)
          [
            Text(
              row.employeeName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            row.record == null
                ? _timeCell(row)
                : Text(
                    AppFormat.time(row.record!.checkIn),
                    textDirection: TextDirection.ltr,
                  ),
            _shortStatus(row),
            _mobileRowMenu(row),
          ],
      ],
    );
  }

  /// Three-dot menu on phone rows. Rows with a record can be edited; rows
  /// without one can register attendance (the same action the desktop pill
  /// performs). Shows a spinner of the same size while registering.
  Widget _mobileRowMenu(AttendanceRow row) {
    if (_busy.contains(_key(row))) {
      return const SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    final canRegister = row.canRegister && widget.onRegister != null;
    final canEdit = onEdit != null && row.record != null;
    if (!canRegister && !canEdit) return const SizedBox(width: 48, height: 48);

    return PopupMenuButton<String>(
      tooltip: 'المزيد',
      icon: const Icon(Icons.more_vert),
      onSelected: (value) {
        if (value == 'register') {
          _register(row);
        } else if (value == 'edit') {
          onEdit!(row);
        }
      },
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        if (canRegister)
          PopupMenuItem<String>(
            value: 'register',
            enabled: _timeFor(row) != null,
            child: const MenuItemLabel(
              icon: Icons.how_to_reg_rounded,
              label: 'تسجيل حضور',
            ),
          ),
        if (canEdit)
          const PopupMenuItem<String>(
            value: 'edit',
            child: MenuItemLabel(
              icon: Icons.edit_outlined,
              label: 'تعديل سجل الحضور',
            ),
          ),
      ],
    );
  }

  void _showDetails(BuildContext context, AttendanceRow row) {
    final record = row.record;
    showDetailSheet(
      context,
      title: row.employeeName,
      imageUrl: row.employeePhotoUrl,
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
      minWidth: 1000,
      columns: const [
        AppTableColumn('الموظف', flex: 4),
        AppTableColumn('التاريخ', flex: 3),
        AppTableColumn('الحضور', flex: 3),
        AppTableColumn('الانصراف', flex: 2),
        AppTableColumn('مدة العمل', flex: 2),
        AppTableColumn('الحالة', flex: 3),
        AppTableColumn('', width: 150),
      ],
      rows: [
        for (final row in rows)
          [
            Row(
              children: [
                AvatarInitials(
                  name: row.employeeName,
                  size: 34,
                  imageUrl: row.employeePhotoUrl,
                ),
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
            row.record == null
                ? _timeCell(row)
                : ltr(AppFormat.time(row.record!.checkIn)),
            row.record?.checkOut == null
                ? _dash
                : ltr(AppFormat.time(row.record!.checkOut!)),
            row.record?.workedDuration == null
                ? _dash
                : Text(AppFormat.duration(row.record!.workedDuration!)),
            _StatusCell(row: row),
            if (row.canRegister)
              _registerButton(row, compact: false)
            else if (onEdit != null && row.record != null)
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
    if (record == null && row.isPending) {
      return const StatusChip(
        label: 'لم يسجّل بعد',
        tone: StatusTone.neutral,
        icon: Icons.hourglass_empty,
      );
    }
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
        if (record.isEarlyDeparture)
          const StatusChip(label: 'انصراف مبكر', tone: StatusTone.warning),
      ],
    );
  }
}

/// Soft green pill (circle on phones) used to register attendance from a row.
/// Keeps the same size while busy so the row does not jump.
class _RegisterButton extends StatelessWidget {
  const _RegisterButton({
    required this.compact,
    required this.busy,
    required this.onPressed,
  });

  final bool compact;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final fg = enabled || busy ? AppColors.success : AppColors.textMuted;
    final bg = enabled || busy ? AppColors.successBg : AppColors.neutralBg;

    final icon = busy
        ? SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        : Icon(Icons.how_to_reg_rounded, size: 18, color: fg);

    final content = compact
        ? SizedBox(width: 36, height: 36, child: Center(child: icon))
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                const SizedBox(width: 6),
                Text(
                  'تسجيل حضور',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );

    return Tooltip(
      message: 'تسجيل حضور',
      child: Material(
        color: bg,
        shape: StadiumBorder(
          side: BorderSide(color: fg.withValues(alpha: 0.35)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: enabled ? onPressed : null,
          child: content,
        ),
      ),
    );
  }
}
