import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/core/usecase/usecase.dart';
import 'package:hr_management/features/employee_portal/domain/entities/portal_entities.dart';
import 'package:hr_management/features/employee_portal/domain/repositories/portal_repository.dart';

class GetMyEmployee implements UseCase<MyEmployee?, NoParams> {
  const GetMyEmployee(this._repository);
  final PortalRepository _repository;

  @override
  Future<Either<Failure, MyEmployee?>> call(NoParams params) =>
      _repository.getMyEmployee();
}

class MonthParams extends Equatable {
  const MonthParams({required this.year, required this.month});
  final int year;
  final int month;

  @override
  List<Object?> get props => [year, month];
}

class GetMyMonthAttendance
    implements UseCase<List<MyAttendanceDay>, MonthParams> {
  const GetMyMonthAttendance(this._repository);
  final PortalRepository _repository;

  @override
  Future<Either<Failure, List<MyAttendanceDay>>> call(MonthParams params) {
    final from = DateTime(params.year, params.month);
    final to = DateTime(params.year, params.month + 1, 0);
    return _repository.getMyAttendance(from: from, to: to);
  }
}

class GetMyMonthSummary implements UseCase<MyMonthSummary?, MonthParams> {
  const GetMyMonthSummary(this._repository);
  final PortalRepository _repository;

  @override
  Future<Either<Failure, MyMonthSummary?>> call(MonthParams params) =>
      _repository.getMyMonthSummary(year: params.year, month: params.month);
}
