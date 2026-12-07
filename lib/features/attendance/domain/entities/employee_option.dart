import 'package:equatable/equatable.dart';
import 'package:hr_management/core/utils/clock_time.dart';

/// Employee info used by the attendance filter and to work out absences.
class EmployeeOption extends Equatable {
  const EmployeeOption({
    required this.id,
    required this.name,
    this.isActive = true,
    this.contractDate,
    this.scheduledCheckIn,
    this.scheduledCheckOut,
    this.photoUrl,
  });

  final String id;
  final String name;
  final bool isActive;

  /// `employees.contract_date`: no absence is counted before it.
  final DateTime? contractDate;

  /// `employees.check_in_time`.
  final ClockTime? scheduledCheckIn;

  /// `employees.check_out_time`.
  final ClockTime? scheduledCheckOut;

  /// Signed URL of the employee photo, when there is one.
  final String? photoUrl;

  @override
  List<Object?> get props => [
    id,
    name,
    isActive,
    contractDate,
    scheduledCheckIn,
    scheduledCheckOut,
    photoUrl,
  ];
}
