import 'package:fpdart/fpdart.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/core/error/guard.dart';
import 'package:hr_management/features/employee_portal/data/datasources/portal_remote_data_source.dart';
import 'package:hr_management/features/employee_portal/domain/entities/portal_entities.dart';
import 'package:hr_management/features/employee_portal/domain/repositories/portal_repository.dart';

class PortalRepositoryImpl implements PortalRepository {
  const PortalRepositoryImpl(this._remote);

  final PortalRemoteDataSource _remote;

  @override
  Future<Either<Failure, MyEmployee?>> getMyEmployee() =>
      guardCall<MyEmployee?>(_remote.getMyEmployee);

  @override
  Future<Either<Failure, List<MyAttendanceDay>>> getMyAttendance({
    required DateTime from,
    required DateTime to,
  }) => guardCall<List<MyAttendanceDay>>(
    () => _remote.getMyAttendance(from: from, to: to),
  );

  @override
  Future<Either<Failure, MyMonthSummary?>> getMyMonthSummary({
    required int year,
    required int month,
  }) => guardCall<MyMonthSummary?>(
    () => _remote.getMyMonthSummary(year: year, month: month),
  );
}
