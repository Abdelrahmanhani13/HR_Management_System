import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/core/usecase/usecase.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_draft.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_query.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_record.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_row.dart';
import 'package:hr_management/features/attendance/domain/entities/employee_option.dart';
import 'package:hr_management/features/attendance/domain/usecases/attendance_usecases.dart';
import 'package:fpdart/fpdart.dart';

class AttendanceListState extends Equatable {
  const AttendanceListState({
    required this.query,
    this.status = ViewStatus.initial,
    this.records = const [],
    this.rows = const [],
    this.employees = const [],
    this.failure,
    this.recordsQuery,
  });

  final AttendanceQuery query;

  /// The query [records] / [rows] were loaded for. While a newer request is
  /// running, [query] already points at the new filters but the rows on screen
  /// still belong to this one.
  final AttendanceQuery? recordsQuery;
  final ViewStatus status;
  final List<AttendanceRecord> records;

  /// Records plus derived absences, as shown in the table.
  final List<AttendanceRow> rows;
  final List<EmployeeOption> employees;
  final Failure? failure;

  AttendanceListState copyWith({
    AttendanceQuery? query,
    ViewStatus? status,
    List<AttendanceRecord>? records,
    List<AttendanceRow>? rows,
    List<EmployeeOption>? employees,
    Failure? failure,
    bool clearFailure = false,
    AttendanceQuery? recordsQuery,
  }) {
    return AttendanceListState(
      query: query ?? this.query,
      status: status ?? this.status,
      records: records ?? this.records,
      rows: rows ?? this.rows,
      employees: employees ?? this.employees,
      failure: clearFailure ? null : (failure ?? this.failure),
      recordsQuery: recordsQuery ?? this.recordsQuery,
    );
  }

  /// True while a request is running and the rows shown are from an earlier
  /// query (or a refresh), i.e. they may be out of date.
  bool get isLoading => status == ViewStatus.loading;

  int get presentCount => rows.where((r) => r.record != null).length;
  int get lateCount =>
      rows.where((r) => r.status == AttendanceDayStatus.late).length;
  int get absentCount => rows.where((r) => r.isAbsent).length;

  /// True when the range is too long to derive absences.
  bool get absenceHidden => !AttendanceRows.canComputeAbsence(query);

  @override
  List<Object?> get props =>
      [query, status, records, rows, employees, failure, recordsQuery];
}

class AttendanceListCubit extends Cubit<AttendanceListState> {
  AttendanceListCubit({
    required GetAttendanceRecords getRecords,
    required GetEmployeeOptions getEmployeeOptions,
    required CreateAttendanceRecord createRecord,
    required UpdateAttendanceRecord updateRecord,
    DateTime Function()? now,
  }) : _getRecords = getRecords,
       _getEmployeeOptions = getEmployeeOptions,
       _createRecord = createRecord,
       _updateRecord = updateRecord,
       _now = now ?? DateTime.now,
       super(
         AttendanceListState(
           query: AttendanceQuery.today((now ?? DateTime.now)()),
         ),
       );

  final GetAttendanceRecords _getRecords;
  final GetEmployeeOptions _getEmployeeOptions;
  final CreateAttendanceRecord _createRecord;
  final UpdateAttendanceRecord _updateRecord;
  final DateTime Function() _now;

  int _requestId = 0;

  /// True when the filters differ from the default (today, all employees).
  bool get hasCustomFilters => state.query != AttendanceQuery.today(_now());

  Future<void> init() async {
    unawaited(_loadEmployeeOptions());
    await load();
  }

  Future<void> load({bool silent = false}) async {
    final requestId = ++_requestId;
    // The query this request is for; filters may change while it runs.
    final query = state.query;
    if (!silent) {
      emit(state.copyWith(status: ViewStatus.loading, clearFailure: true));
    }
    final result = await _getRecords(query);
    // Ignore stale responses (the user changed filters meanwhile): only the
    // latest request may touch the state, whether it succeeded or failed.
    if (isClosed || requestId != _requestId) return;
    result.fold(
      (failure) =>
          emit(state.copyWith(status: ViewStatus.failure, failure: failure)),
      (records) => emit(
        state.copyWith(
          status: ViewStatus.success,
          records: records,
          recordsQuery: query,
          rows: _buildRows(records, state.employees, query),
          clearFailure: true,
        ),
      ),
    );
  }

  Future<void> setRange(DateTime from, DateTime to) {
    emit(
      state.copyWith(
        query: state.query.copyWith(from: from, to: to),
      ),
    );
    return load();
  }

  /// Shows a single calendar day (any past day up to today).
  Future<void> setDay(DateTime day) {
    final d = dateOnly(day);
    return setRange(d, d);
  }

  /// Moves a single-day view by [days] (negative = earlier). Does nothing for
  /// multi-day ranges or when the result would be after today.
  Future<void> shiftDay(int days) async {
    final query = state.query;
    if (!query.isSingleDay) return;
    final from = query.from;
    final target = DateTime(from.year, from.month, from.day + days);
    if (target.isAfter(dateOnly(_now()))) return;
    await setDay(target);
  }

  /// After an import: makes sure the imported days are visible. Keeps the
  /// current filters when they already cover them, otherwise shows exactly
  /// the imported range for all employees.
  Future<void> showImported(DateTime from, DateTime to) {
    final q = state.query;
    final covered = q.employeeId == null &&
        !dateOnly(from).isBefore(dateOnly(q.from)) &&
        !dateOnly(to).isAfter(dateOnly(q.to));
    if (covered) return load(silent: true);
    emit(
      state.copyWith(
        query: AttendanceQuery(from: dateOnly(from), to: dateOnly(to)),
      ),
    );
    return load();
  }

  Future<void> setEmployee(String? employeeId) {
    emit(
      state.copyWith(
        query: employeeId == null
            ? state.query.copyWith(clearEmployee: true)
            : state.query.copyWith(employeeId: employeeId),
      ),
    );
    return load();
  }

  Future<void> resetFilters() {
    emit(state.copyWith(query: AttendanceQuery.today(_now())));
    return load();
  }

  Future<Either<Failure, AttendanceRecord>> saveRecord({
    String? recordId,
    required AttendanceDraft draft,
  }) async {
    final result = recordId == null
        ? await _createRecord(draft)
        : await _updateRecord(
            UpdateAttendanceParams(id: recordId, draft: draft),
          );
    final saved = result.fold((_) => false, (_) => true);
    if (saved && !isClosed) await load(silent: true);
    return result;
  }

  List<AttendanceRow> _buildRows(
    List<AttendanceRecord> records,
    List<EmployeeOption> employees,
    AttendanceQuery query,
  ) => AttendanceRows.build(
    records: records,
    employees: employees,
    query: query,
    now: _now(),
  );

  Future<void> _loadEmployeeOptions() async {
    final result = await _getEmployeeOptions(const NoParams());
    if (isClosed) return;
    // A failure here only hides the employee filter options.
    result.fold((_) {}, (employees) {
      emit(
        state.copyWith(
          employees: employees,
          // Rebuild against the query the records were loaded for, not the
          // (possibly newer) filters of a request that is still running.
          rows: state.recordsQuery == null
              ? state.rows
              : _buildRows(state.records, employees, state.recordsQuery!),
        ),
      );
    });
  }
}
