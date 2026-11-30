import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/core/usecase/usecase.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/features/employees/domain/entities/department.dart';
import 'package:hr_management/features/employees/domain/entities/employee.dart';
import 'package:hr_management/features/employees/domain/entities/employee_query.dart';
import 'package:hr_management/features/employees/domain/usecases/employee_usecases.dart';

class EmployeesState extends Equatable {
  const EmployeesState({
    this.status = ViewStatus.initial,
    this.employees = const [],
    this.departments = const [],
    this.query = const EmployeeQuery(),
    this.failure,
    this.updatingIds = const {},
    this.actionFailure,
    this.actionEpoch = 0,
  });

  final ViewStatus status;
  final List<Employee> employees;
  final List<Department> departments;
  final EmployeeQuery query;
  final Failure? failure;

  /// Employees whose active/inactive status is being changed right now.
  final Set<String> updatingIds;

  /// Failure of the last status change, plus the employee it belongs to.
  /// [actionEpoch] increments on every failure so listeners fire even when
  /// the same failure repeats.
  final Failure? actionFailure;
  final int actionEpoch;

  EmployeesState copyWith({
    ViewStatus? status,
    List<Employee>? employees,
    List<Department>? departments,
    EmployeeQuery? query,
    Failure? failure,
    bool clearFailure = false,
    Set<String>? updatingIds,
    Failure? actionFailure,
    int? actionEpoch,
  }) {
    return EmployeesState(
      status: status ?? this.status,
      employees: employees ?? this.employees,
      departments: departments ?? this.departments,
      query: query ?? this.query,
      failure: clearFailure ? null : (failure ?? this.failure),
      updatingIds: updatingIds ?? this.updatingIds,
      actionFailure: actionFailure ?? this.actionFailure,
      actionEpoch: actionEpoch ?? this.actionEpoch,
    );
  }

  @override
  List<Object?> get props => [
    status,
    employees,
    departments,
    query,
    failure,
    updatingIds,
    actionFailure,
    actionEpoch,
  ];
}

class EmployeesCubit extends Cubit<EmployeesState> {
  EmployeesCubit({
    required GetEmployees getEmployees,
    required GetDepartments getDepartments,
    required SetEmployeeActive setEmployeeActive,
    this.searchDebounce = const Duration(milliseconds: 350),
  })  : _getEmployees = getEmployees,
        _getDepartments = getDepartments,
        _setEmployeeActive = setEmployeeActive,
        super(const EmployeesState());

  final GetEmployees _getEmployees;
  final GetDepartments _getDepartments;
  final SetEmployeeActive _setEmployeeActive;
  final Duration searchDebounce;

  Timer? _debounce;
  int _requestId = 0;

  /// Loads the department filter options and the first page of employees.
  Future<void> init() async {
    unawaited(_loadDepartments());
    await load();
  }

  /// Loads employees for the current query. With [silent] the current list
  /// stays on screen (used for pull-to-refresh and returning from a detail).
  Future<void> load({bool silent = false}) async {
    final requestId = ++_requestId;
    if (!silent) {
      emit(state.copyWith(status: ViewStatus.loading, clearFailure: true));
    }
    final result = await _getEmployees(state.query);
    // Ignore stale responses (the user changed filters meanwhile).
    if (isClosed || requestId != _requestId) return;
    result.fold(
      (failure) => emit(
        state.copyWith(status: ViewStatus.failure, failure: failure),
      ),
      (employees) => emit(
        state.copyWith(
          status: ViewStatus.success,
          employees: employees,
          clearFailure: true,
        ),
      ),
    );
  }

  void search(String text) {
    _debounce?.cancel();
    emit(state.copyWith(query: state.query.copyWith(searchText: text)));
    _debounce = Timer(searchDebounce, load);
  }

  Future<void> setDepartment(String? departmentId) {
    _debounce?.cancel();
    emit(
      state.copyWith(
        query: departmentId == null
            ? state.query.copyWith(clearDepartment: true)
            : state.query.copyWith(departmentId: departmentId),
      ),
    );
    return load();
  }

  Future<void> setActiveFilter(EmployeeActiveFilter filter) {
    _debounce?.cancel();
    emit(state.copyWith(query: state.query.copyWith(activeFilter: filter)));
    return load();
  }

  Future<void> clearFilters() {
    _debounce?.cancel();
    emit(state.copyWith(query: const EmployeeQuery()));
    return load();
  }

  /// Activates or deactivates [employee] straight from the list, through the
  /// same use case the details screen uses (RLS / DB guards still apply).
  ///
  /// The list is only changed after the backend confirms, so a failure leaves
  /// the row exactly as it was. Repeated calls for an employee whose request
  /// is still running are ignored.
  Future<void> setEmployeeActive(
    Employee employee, {
    required bool isActive,
  }) async {
    final id = employee.id;
    if (state.updatingIds.contains(id)) return;
    emit(state.copyWith(updatingIds: {...state.updatingIds, id}));

    final result = await _setEmployeeActive(
      SetEmployeeActiveParams(id: id, isActive: isActive),
    );
    if (isClosed) return;

    final remaining = {...state.updatingIds}..remove(id);
    result.fold(
      (failure) => emit(
        state.copyWith(
          updatingIds: remaining,
          actionFailure: failure,
          actionEpoch: state.actionEpoch + 1,
        ),
      ),
      (updated) {
        final filter = state.query.activeFilter;
        final stillMatches =
            filter == EmployeeActiveFilter.all ||
            (filter == EmployeeActiveFilter.active) == updated.isActive;
        final employees = <Employee>[
          for (final e in state.employees)
            if (e.id != id)
              e
            else if (stillMatches)
              updated,
        ];
        emit(state.copyWith(updatingIds: remaining, employees: employees));
      },
    );
  }

  Future<void> _loadDepartments() async {
    final result = await _getDepartments(const NoParams());
    if (isClosed) return;
    // A department failure only hides the department filter; the list itself
    // reports its own errors.
    result.fold((_) {}, (departments) {
      emit(state.copyWith(departments: departments));
    });
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
