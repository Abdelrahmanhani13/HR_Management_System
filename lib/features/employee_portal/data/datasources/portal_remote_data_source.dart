import 'package:hr_management/core/error/supabase_error_mapper.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/features/employee_portal/data/models/portal_models.dart';
import 'package:hr_management/features/employee_portal/domain/entities/portal_entities.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Talks to the read-only `get_my_*` functions. Each of them filters by
/// `auth.uid()` in the database, so the app can only ever receive the signed-in
/// employee's own data.
class PortalRemoteDataSource {
  const PortalRemoteDataSource(this._client);

  final SupabaseClient _client;

  Future<MyEmployee?> getMyEmployee() => runSupabase(() async {
    final res = await _client.rpc('get_my_employee');
    if (res == null) return null;
    return myEmployeeFromJson(Map<String, dynamic>.from(res as Map));
  });

  Future<List<MyAttendanceDay>> getMyAttendance({
    required DateTime from,
    required DateTime to,
  }) => runSupabase(() async {
    final res = await _client.rpc(
      'get_my_attendance',
      params: {'p_from': AppFormat.sqlDate(from), 'p_to': AppFormat.sqlDate(to)},
    );
    if (res is! List) return const <MyAttendanceDay>[];
    return [
      for (final row in res)
        myAttendanceFromJson(Map<String, dynamic>.from(row as Map)),
    ];
  });

  Future<MyMonthSummary?> getMyMonthSummary({
    required int year,
    required int month,
  }) => runSupabase(() async {
    final res = await _client.rpc(
      'get_my_month_summary',
      params: {'p_year': year, 'p_month': month},
    );
    if (res == null) return null;
    return myMonthSummaryFromJson(Map<String, dynamic>.from(res as Map));
  });
}
