import 'package:flutter/material.dart';
import 'package:fpdart/fpdart.dart' show Either;
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/clock_time.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/widgets/app_feedback_dialog.dart';
import 'package:hr_management/core/widgets/form_fields.dart';
import 'package:hr_management/core/widgets/inline_banner.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_draft.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_record.dart';
import 'package:hr_management/features/attendance/domain/entities/employee_option.dart';

class AttendanceEntryDialog extends StatefulWidget {
  const AttendanceEntryDialog({
    required this.employees,
    required this.onSave,
    super.key,
    this.record,
  });

  final List<EmployeeOption> employees;
  final AttendanceRecord? record;
  final Future<Either<Failure, AttendanceRecord>> Function(
    String? recordId,
    AttendanceDraft draft,
  )
  onSave;

  @override
  State<AttendanceEntryDialog> createState() => _AttendanceEntryDialogState();
}

class _AttendanceEntryDialogState extends State<AttendanceEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _checkInKey = GlobalKey<FormFieldState<ClockTime>>();
  final _checkOutKey = GlobalKey<FormFieldState<ClockTime>>();

  String? _employeeId;
  DateTime? _date;
  ClockTime? _checkIn;
  ClockTime? _checkOut;
  late bool _hasCheckOut;
  bool _submitting = false;

  /// True once the user typed/picked a check-in time. From then on, changing
  /// the employee never overwrites it.
  bool _checkInEdited = false;

  /// Same for the check-out time.
  late bool _checkOutEdited;

  bool get _isEditing => widget.record != null;

  EmployeeOption? get _selectedEmployee {
    for (final e in widget.employees) {
      if (e.id == _employeeId) return e;
    }
    return null;
  }

  ClockTime? get _scheduledCheckIn => _selectedEmployee?.scheduledCheckIn;
  ClockTime? get _scheduledCheckOut => _selectedEmployee?.scheduledCheckOut;

  /// Sets the check-out field to [value] (updates the field's own state too).
  void _setCheckOut(ClockTime? value) {
    _checkOut = value;
    _checkOutKey.currentState?.didChange(value);
  }

  /// Sets the check-in field to [value] (updates the field's own state too).
  void _setCheckIn(ClockTime? value) {
    _checkIn = value;
    _checkInKey.currentState?.didChange(value);
  }

  /// New record only: uses the employee's scheduled shift start as the
  /// default, unless the user already chose a time. Existing records keep
  /// their recorded check-in.
  void _onEmployeeChanged(String? value) {
    setState(() => _employeeId = value);
    if (!_isEditing && !_checkInEdited) _setCheckIn(_scheduledCheckIn);
    if (_hasCheckOut && !_checkOutEdited) _setCheckOut(_scheduledCheckOut);
  }

  @override
  void initState() {
    super.initState();
    _employeeId = widget.record?.employeeId;
    _date = widget.record?.date ?? dateOnly(DateTime.now());
    _checkIn = widget.record?.checkIn;
    _checkOut = widget.record?.checkOut;
    _hasCheckOut = widget.record?.checkOut != null;
    _checkOutEdited = widget.record?.checkOut != null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final employeeId = _employeeId;
    final date = _date;
    final checkIn = _checkIn;
    if (employeeId == null || date == null || checkIn == null) return;

    setState(() => _submitting = true);

    final result = await widget.onSave(
      widget.record?.id,
      AttendanceDraft(
        employeeId: employeeId,
        date: dateOnly(date),
        checkIn: checkIn,
        checkOut: _hasCheckOut ? _checkOut : null,
      ),
    );
    if (!mounted) return;
    result.fold(
      (failure) {
        setState(() => _submitting = false);
        AppFeedback.error(context, failure: failure, onRetry: _submit);
      },
      (_) => Navigator.of(context).pop(true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final now = dateOnly(DateTime.now());

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 720),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  record == null ? 'تسجيل حضور' : 'تعديل سجل الحضور',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                if (widget.employees.isEmpty)
                  const InlineBanner(
                    message: 'لا توجد بيانات موظفين متاحة للاختيار.',
                    tone: StatusTone.warning,
                    icon: Icons.info_outline,
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _employeeId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'الموظف',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    items: [
                      for (final employee in widget.employees)
                        DropdownMenuItem(
                          value: employee.id,
                          child: Text(
                            employee.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _onEmployeeChanged,
                    validator: (value) => value == null ? 'اختر الموظف.' : null,
                  ),
                const SizedBox(height: AppSpacing.sm),
                AppDateField(
                  label: 'تاريخ الحضور',
                  initialValue: _date,
                  firstDate: DateTime(2008),
                  lastDate: now,
                  onChanged: (value) => _date = value,
                  validator: (value) =>
                      value == null ? 'اختر تاريخ الحضور.' : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTimeField(
                  key: _checkInKey,
                  label: 'وقت الحضور',
                  initialValue: _checkIn,
                  entryMode: TimePickerEntryMode.input,
                  onChanged: (value) => setState(() {
                    _checkIn = value;
                    _checkInEdited = true;
                  }),
                  validator: (value) =>
                      value == null ? 'أدخل وقت الحضور.' : null,
                ),
                if (!_isEditing && _scheduledCheckIn != null)
                  _ScheduledHint(
                    label: 'وقت الدوام المجدول',
                    scheduled: _scheduledCheckIn!,
                    differs: _checkIn != _scheduledCheckIn,
                    onReset: () => setState(() {
                      _checkInEdited = false;
                      _setCheckIn(_scheduledCheckIn);
                    }),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _hasCheckOut,
                  title: const Text('تسجيل وقت الانصراف'),
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (value) => setState(() {
                    _hasCheckOut = value ?? false;
                    if (!_hasCheckOut) {
                      _checkOut = null;
                      _checkOutEdited = false;
                    } else if (_checkOut == null) {
                      // Default to the employee's scheduled shift end.
                      _checkOut = _scheduledCheckOut;
                    }
                  }),
                ),
                if (_hasCheckOut)
                  AppTimeField(
                    key: _checkOutKey,
                    label: 'وقت الانصراف',
                    initialValue: _checkOut,
                    entryMode: TimePickerEntryMode.input,
                    onChanged: (value) => setState(() {
                      _checkOut = value;
                      _checkOutEdited = true;
                    }),
                    validator: (value) {
                      if (value == null) return 'أدخل وقت الانصراف.';
                      if (_checkIn != null && !value.isAfter(_checkIn!)) {
                        return 'يجب أن يكون الانصراف بعد الحضور.';
                      }
                      return null;
                    },
                  ),
                if (_hasCheckOut && _scheduledCheckOut != null)
                  _ScheduledHint(
                    label: 'وقت الانصراف المجدول',
                    scheduled: _scheduledCheckOut!,
                    differs: _checkOut != _scheduledCheckOut,
                    onReset: () => setState(() {
                      _checkOutEdited = false;
                      _setCheckOut(_scheduledCheckOut);
                    }),
                  ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    OutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('إلغاء'),
                    ),
                    FilledButton(
                      onPressed: _submitting || widget.employees.isEmpty
                          ? null
                          : _submit,
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_isEditing ? 'حفظ' : 'تسجيل حضور'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows the employee's scheduled start and, when the entered time differs,
/// a shortcut to go back to it.
class _ScheduledHint extends StatelessWidget {
  const _ScheduledHint({
    required this.label,
    required this.scheduled,
    required this.differs,
    required this.onReset,
  });

  final String label;
  final ClockTime scheduled;
  final bool differs;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            '$label: ${AppFormat.time(scheduled)}',
            style: textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (differs)
            TextButton(
              onPressed: onReset,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text('استخدام وقت الدوام'),
            ),
        ],
      ),
    );
  }
}
