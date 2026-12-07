import 'package:hr_management/core/utils/clock_time.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/features/employee_portal/domain/entities/portal_entities.dart';

MyEmployee myEmployeeFromJson(Map<String, dynamic> json) => MyEmployee(
  id: json['id'] as String,
  fullName: json['full_name'] as String,
  address: (json['address'] as String?) ?? '',
  dateOfBirth: AppFormat.parseSqlDate(json['date_of_birth'] as String),
  gender: (json['gender'] as String?) ?? 'male',
  nationality: (json['nationality'] as String?) ?? '',
  phone: (json['phone'] as String?) ?? '',
  nationalId: (json['national_id'] as String?) ?? '',
  contractDate: AppFormat.parseSqlDate(json['contract_date'] as String),
  checkInTime: ClockTime.parse(json['check_in_time'] as String),
  checkOutTime: ClockTime.parse(json['check_out_time'] as String),
  departmentName: json['department_name'] as String?,
);

MyAttendanceDay myAttendanceFromJson(Map<String, dynamic> json) =>
    MyAttendanceDay(
      id: json['id'] as String,
      date: AppFormat.parseSqlDate(json['attendance_date'] as String),
      checkIn: ClockTime.parse(json['check_in'] as String),
      checkOut: json['check_out'] == null
          ? null
          : ClockTime.parse(json['check_out'] as String),
    );

MyMonthSummary myMonthSummaryFromJson(Map<String, dynamic> json) =>
    MyMonthSummary(
      year: (json['year'] as num).toInt(),
      month: (json['month'] as num).toInt(),
      presentDays: (json['present_days'] as num).toInt(),
      lateDays: (json['late_days'] as num).toInt(),
      absentDays: (json['absent_days'] as num).toInt(),
      workingDays: (json['working_days'] as num).toInt(),
    );
