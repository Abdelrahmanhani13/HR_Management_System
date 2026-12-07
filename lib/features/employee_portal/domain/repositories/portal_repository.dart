import 'package:fpdart/fpdart.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/features/employee_portal/domain/entities/portal_entities.dart';

abstract class PortalRepository {
  /// `Right(null)` when no active employee is linked to the account.
  Future<Either<Failure, MyEmployee?>> getMyEmployee();

  Future<Either<Failure, List<MyAttendanceDay>>> getMyAttendance({
    required DateTime from,
    required DateTime to,
  });

  Future<Either<Failure, MyMonthSummary?>> getMyMonthSummary({
    required int year,
    required int month,
  });
}
