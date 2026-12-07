import 'package:equatable/equatable.dart';
import 'package:hr_management/core/utils/clock_time.dart';

/// The signed-in employee's own record (limited columns; no salary).
class MyEmployee extends Equatable {
  const MyEmployee({
    required this.id,
    required this.fullName,
    required this.address,
    required this.dateOfBirth,
    required this.gender,
    required this.nationality,
    required this.phone,
    required this.nationalId,
    required this.contractDate,
    required this.checkInTime,
    required this.checkOutTime,
    this.departmentName,
  });

  final String id;
  final String fullName;
  final String address;
  final DateTime dateOfBirth;

  /// `male` / `female`, as stored.
  final String gender;
  final String nationality;
  final String phone;
  final String nationalId;
  final DateTime contractDate;

  /// Scheduled shift.
  final ClockTime checkInTime;
  final ClockTime checkOutTime;
  final String? departmentName;

  String get genderLabel => gender == 'female' ? 'أنثى' : 'ذكر';

  @override
  List<Object?> get props => [
    id,
    fullName,
    address,
    dateOfBirth,
    gender,
    nationality,
    phone,
    nationalId,
    contractDate,
    checkInTime,
    checkOutTime,
    departmentName,
  ];
}

class MyAttendanceDay extends Equatable {
  const MyAttendanceDay({
    required this.id,
    required this.date,
    required this.checkIn,
    this.checkOut,
  });

  final String id;
  final DateTime date;
  final ClockTime checkIn;
  final ClockTime? checkOut;

  /// Same rule as `get_my_month_summary`: late when the check-in is after the
  /// scheduled start.
  bool isLate(ClockTime scheduledStart) =>
      checkIn.totalSeconds > scheduledStart.totalSeconds;

  @override
  List<Object?> get props => [id, date, checkIn, checkOut];
}

/// Figures computed by the database (`get_my_month_summary`); the app shows
/// them as they are and does not recompute attendance rules.
class MyMonthSummary extends Equatable {
  const MyMonthSummary({
    required this.year,
    required this.month,
    required this.presentDays,
    required this.lateDays,
    required this.absentDays,
    required this.workingDays,
  });

  final int year;
  final int month;
  final int presentDays;
  final int lateDays;
  final int absentDays;
  final int workingDays;

  @override
  List<Object?> get props =>
      [year, month, presentDays, lateDays, absentDays, workingDays];
}
