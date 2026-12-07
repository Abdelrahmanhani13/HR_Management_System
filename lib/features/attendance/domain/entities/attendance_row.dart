import 'package:equatable/equatable.dart';
import 'package:hr_management/core/utils/clock_time.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_query.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_record.dart';
import 'package:hr_management/features/attendance/domain/entities/employee_option.dart';

enum AttendanceDayStatus { onTime, late, absent }

class AttendanceRules {
  AttendanceRules._();

  /// Days off. No absence is generated for these days.
  /// Adjust to your company's weekend.
  static const Set<int> weekendDays = {DateTime.friday, DateTime.saturday};

  /// Absence is only computed for ranges up to this many days.
  static const int maxAbsenceRangeDays = 62;
}

/// One line of the attendance table: either a real record or a derived
/// absence (active employee with no record on a working day).
class AttendanceRow extends Equatable {
  const AttendanceRow({
    required this.employeeId,
    required this.employeeName,
    required this.date,
    this.record,
    this.scheduledCheckIn,
    this.isPending = false,
    this.employeePhotoUrl,
  });

  final String employeeId;
  final String employeeName;

  /// Signed URL of the employee photo, when there is one.
  final String? employeePhotoUrl;
  final DateTime date;

  /// `null` means there is no check-in yet (absent, or [isPending]).
  final AttendanceRecord? record;

  /// The employee's scheduled shift start; the default value when registering
  /// attendance from this row.
  final ClockTime? scheduledCheckIn;

  /// Today, shift not started yet: no record, but not absent either. The row
  /// still lets the admin register an early arrival.
  final bool isPending;

  bool get isAbsent => record == null && !isPending;

  /// Attendance can be registered from this row (there is no record yet).
  bool get canRegister => record == null;

  AttendanceDayStatus get status {
    final r = record;
    if (r == null) return AttendanceDayStatus.absent;
    return r.arrivalStatus == ArrivalStatus.late
        ? AttendanceDayStatus.late
        : AttendanceDayStatus.onTime;
  }

  /// Minutes after the scheduled shift start, when late.
  int? get lateMinutes {
    final r = record;
    final scheduled = r?.scheduledCheckIn;
    if (r == null || scheduled == null) return null;
    final diff = r.checkIn.asDuration - scheduled.asDuration;
    return diff.inMinutes > 0 ? diff.inMinutes : null;
  }

  @override
  List<Object?> get props =>
      [
        employeeId,
        employeeName,
        employeePhotoUrl,
        date,
        record,
        scheduledCheckIn,
        isPending,
      ];
}

class AttendanceRows {
  AttendanceRows._();

  static List<DateTime> _days(AttendanceQuery query) {
    final days = <DateTime>[];
    for (var d = dateOnly(query.from);
        !d.isAfter(dateOnly(query.to));
        d = DateTime(d.year, d.month, d.day + 1)) {
      days.add(d);
    }
    return days;
  }

  static bool canComputeAbsence(AttendanceQuery query) =>
      _days(query).length <= AttendanceRules.maxAbsenceRangeDays;

  /// Merges real records with derived absences, newest day first.
  static List<AttendanceRow> build({
    required List<AttendanceRecord> records,
    required List<EmployeeOption> employees,
    required AttendanceQuery query,
    required DateTime now,
  }) {
    final today = dateOnly(now);
    final nowClock = ClockTime.fromDateTime(now);
    final withAbsence = canComputeAbsence(query);

    final byDay = <DateTime, List<AttendanceRecord>>{};
    for (final r in records) {
      byDay.putIfAbsent(dateOnly(r.date), () => []).add(r);
    }

    final photos = {for (final e in employees) e.id: e.photoUrl};
    final rows = <AttendanceRow>[];
    for (final day in _days(query).reversed) {
      final dayRecords = byDay[day] ?? const <AttendanceRecord>[];
      for (final r in dayRecords) {
        rows.add(
          AttendanceRow(
            employeeId: r.employeeId,
            employeeName: r.employeeName ?? 'موظف غير معروف',
            employeePhotoUrl: photos[r.employeeId],
            date: day,
            record: r,
          ),
        );
      }

      if (!withAbsence ||
          day.isAfter(today) ||
          AttendanceRules.weekendDays.contains(day.weekday)) {
        continue;
      }

      final present = dayRecords.map((r) => r.employeeId).toSet();
      final absent = employees.where((e) {
        if (!e.isActive || present.contains(e.id)) return false;
        if (query.employeeId != null && query.employeeId != e.id) return false;
        final contract = e.contractDate;
        if (contract != null && dateOnly(contract).isAfter(day)) return false;
        return true;
      }).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

      for (final e in absent) {
        // Today: not absent until the shift start has passed.
        final start = e.scheduledCheckIn;
        final pending =
            day == today && start != null && !nowClock.isAfter(start);
        rows.add(
          AttendanceRow(
            employeeId: e.id,
            employeeName: e.name,
            employeePhotoUrl: e.photoUrl,
            date: day,
            scheduledCheckIn: start,
            isPending: pending,
          ),
        );
      }
    }
    return rows;
  }
}
