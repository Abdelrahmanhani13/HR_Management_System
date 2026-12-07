import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/core/usecase/usecase.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/features/employee_portal/domain/entities/portal_entities.dart';
import 'package:hr_management/features/employee_portal/domain/usecases/portal_usecases.dart';

class PortalState extends Equatable {
  const PortalState({
    required this.year,
    required this.month,
    this.status = ViewStatus.initial,
    this.employee,
    this.summary,
    this.days = const [],
    this.failure,
  });

  final int year;
  final int month;
  final ViewStatus status;
  final MyEmployee? employee;
  final MyMonthSummary? summary;
  final List<MyAttendanceDay> days;
  final Failure? failure;

  bool get isLoading => status == ViewStatus.loading;

  PortalState copyWith({
    int? year,
    int? month,
    ViewStatus? status,
    MyEmployee? employee,
    MyMonthSummary? summary,
    List<MyAttendanceDay>? days,
    Failure? failure,
    bool clearFailure = false,
  }) => PortalState(
    year: year ?? this.year,
    month: month ?? this.month,
    status: status ?? this.status,
    employee: employee ?? this.employee,
    summary: summary ?? this.summary,
    days: days ?? this.days,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props =>
      [year, month, status, employee, summary, days, failure];
}

class PortalCubit extends Cubit<PortalState> {
  PortalCubit({
    required GetMyEmployee getMyEmployee,
    required GetMyMonthSummary getMonthSummary,
    required GetMyMonthAttendance getMonthAttendance,
    DateTime Function()? now,
  }) : _getMyEmployee = getMyEmployee,
       _getSummary = getMonthSummary,
       _getAttendance = getMonthAttendance,
       _now = now ?? DateTime.now,
       super(
         PortalState(
           year: (now ?? DateTime.now)().year,
           month: (now ?? DateTime.now)().month,
         ),
       );

  final GetMyEmployee _getMyEmployee;
  final GetMyMonthSummary _getSummary;
  final GetMyMonthAttendance _getAttendance;
  final DateTime Function() _now;

  int _requestId = 0;

  bool get canGoNext {
    final now = _now();
    return state.year < now.year ||
        (state.year == now.year && state.month < now.month);
  }

  Future<void> init() => load();

  Future<void> previousMonth() => _goTo(state.year, state.month - 1);

  Future<void> nextMonth() async {
    if (!canGoNext) return;
    await _goTo(state.year, state.month + 1);
  }

  Future<void> _goTo(int year, int month) {
    final d = DateTime(year, month);
    emit(state.copyWith(year: d.year, month: d.month));
    return load();
  }

  /// Loads the employee (once) and the selected month. Only the latest request
  /// may update the state, so quickly switching months never shows an older
  /// month's data.
  Future<void> load({bool silent = false}) async {
    final requestId = ++_requestId;
    final params = MonthParams(year: state.year, month: state.month);
    if (!silent) {
      emit(state.copyWith(status: ViewStatus.loading, clearFailure: true));
    }

    // Start everything first so the requests run in parallel.
    final employeeFuture = state.employee == null
        ? _getMyEmployee(const NoParams())
        : null;
    final summaryFuture = _getSummary(params);
    final daysFuture = _getAttendance(params);

    final employeeResult = await employeeFuture;
    final summaryResult = await summaryFuture;
    final daysResult = await daysFuture;
    if (isClosed || requestId != _requestId) return;

    Failure? failure;
    var employee = state.employee;
    MyMonthSummary? summary;
    var days = const <MyAttendanceDay>[];

    if (employeeResult != null) {
      failure = employeeResult.fold((f) => f, (_) => null);
      employee = employeeResult.getOrElse((_) => null);
    }
    failure ??= summaryResult.fold((f) => f, (_) => null);
    summary = summaryResult.getOrElse((_) => null);
    failure ??= daysResult.fold((f) => f, (_) => null);
    days = daysResult.getOrElse((_) => const []);

    if (failure == null && employee == null) {
      failure = const NotFoundFailure(
        'لم يتم العثور على سجل الموظف المرتبط بحسابك.',
      );
    }
    if (failure != null) {
      emit(state.copyWith(status: ViewStatus.failure, failure: failure));
      return;
    }
    emit(
      state.copyWith(
        status: ViewStatus.success,
        employee: employee,
        summary: summary,
        days: days,
        clearFailure: true,
      ),
    );
  }
}
