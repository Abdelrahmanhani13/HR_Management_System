import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:hr_management/core/error/supabase_error_mapper.dart';
import 'package:hr_management/features/employees/data/datasources/employee_remote_data_source.dart';
import 'package:hr_management/features/employees/data/models/department_model.dart';
import 'package:hr_management/features/employees/data/models/employee_draft_mapper.dart';
import 'package:hr_management/features/employees/data/models/employee_model.dart';
import 'package:hr_management/features/employees/domain/entities/employee_draft.dart';
import 'package:hr_management/features/employees/domain/entities/employee_query.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EmployeeRemoteDataSourceImpl implements EmployeeRemoteDataSource {
  const EmployeeRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  /// Matches `EmployeeModel.fromJson`: the department comes back nested under
  /// `departments`.
  static const String _select = '*, departments(name)';

  static const String _photoBucket = 'employee-photos';
  static const int _photoUrlSeconds = 3600;

  /// Turns rows into models and adds a signed photo URL to those that have a
  /// `photo_path`. One batch call for the whole list. A photo problem must
  /// never break the employee list, so failures just mean "no photo".
  Future<List<EmployeeModel>> _toModels(List<Map<String, dynamic>> rows) async {
    final paths = <String>{
      for (final r in rows)
        if (r['photo_path'] is String) r['photo_path'] as String,
    }.toList();

    final urls = <String, String>{};
    if (paths.isNotEmpty) {
      try {
        final signed = await _client.storage
            .from(_photoBucket)
            .createSignedUrls(paths, _photoUrlSeconds);
        // Same order as [paths].
        for (var i = 0; i < signed.length && i < paths.length; i++) {
          urls[paths[i]] = signed[i].signedUrl;
        }
      } catch (e) {
        if (kDebugMode) debugPrint('[storage] signing photo urls failed: $e');
      }
    }
    return [
      for (final r in rows)
        EmployeeModel.fromJson(r, photoUrl: urls[r['photo_path']]),
    ];
  }

  Future<EmployeeModel> _toModel(Map<String, dynamic> row) async =>
      (await _toModels([row])).first;

  static const Map<String, String> _uniqueFields = {
    'phone': 'رقم التليفون مسجل لموظف آخر.',
    'national_id': 'الرقم القومي مسجل لموظف آخر.',
  };

  /// CHECK constraint name -> the field that shows the message.
  static const Map<String, FieldMessage> _checkFields = {
    'employees_phone_eg_chk': (
      field: 'phone',
      message: 'أدخل رقم موبايل مصري صحيح (مثال: 01012345678)',
    ),
    'employees_national_id_format_chk': (
      field: 'national_id',
      message: 'الرقم القومي غير صحيح',
    ),
    'employees_national_id_dob_chk': (
      field: 'national_id',
      message: 'الرقم القومي لا يطابق تاريخ الميلاد',
    ),
    'employees_national_id_gender_chk': (
      field: 'national_id',
      message: 'الرقم القومي لا يطابق النوع',
    ),
  };

  /// Removes characters that have a meaning inside a PostgREST `or(...)`
  /// filter, so user input can never change the structure of the filter.
  static String _sanitize(String raw) =>
      raw.trim().replaceAll(RegExp(r'[,()"\\]'), ' ').trim();

  @override
  Future<List<EmployeeModel>> getEmployees(EmployeeQuery query) {
    return runSupabase(() async {
      var request = _client.from('employees').select(_select);

      final text = _sanitize(query.searchText);
      if (text.isNotEmpty) {
        request = request.or(
          'full_name.ilike.%$text%,phone.ilike.%$text%,national_id.ilike.%$text%',
        );
      }
      if (query.departmentId != null) {
        request = request.eq('department_id', query.departmentId!);
      }
      switch (query.activeFilter) {
        case EmployeeActiveFilter.active:
          request = request.eq('is_active', true);
        case EmployeeActiveFilter.inactive:
          request = request.eq('is_active', false);
        case EmployeeActiveFilter.all:
          break;
      }

      final rows = await request.order('full_name');
      return _toModels(rows);
    });
  }

  @override
  Future<EmployeeModel> getEmployeeById(String id) {
    return runSupabase(
      () async {
        final row = await _client
            .from('employees')
            .select(_select)
            .eq('id', id)
            .single();
        return _toModel(row);
      },
      singleRowMessage: 'الموظف غير موجود أو ليس لديك صلاحية عرضه.',
    );
  }

  @override
  Future<List<DepartmentModel>> getDepartments() {
    return runSupabase(() async {
      final rows = await _client.from('departments').select().order('name');
      return rows.map(DepartmentModel.fromJson).toList();
    });
  }

  @override
  Future<EmployeeModel> createEmployee(EmployeeDraft draft) {
    return runSupabase(
      () async {
        final row = await _client
            .from('employees')
            .insert(draft.toJson())
            .select(_select)
            .single();
        return _toModel(row);
      },
      uniqueFields: _uniqueFields,
      checkFields: _checkFields,
    );
  }

  @override
  Future<EmployeeModel> updateEmployee(String id, EmployeeDraft draft) {
    // `updated_at` is maintained by trg_employees_updated_at (handle_updated_at).
    return runSupabase(
      () async {
        final row = await _client
            .from('employees')
            .update(draft.toJson())
            .eq('id', id)
            .select(_select)
            .single();
        return _toModel(row);
      },
      uniqueFields: _uniqueFields,
      checkFields: _checkFields,
      singleRowMessage: 'الموظف غير موجود أو ليس لديك صلاحية تعديله.',
    );
  }

  @override
  Future<EmployeeModel> setEmployeeActive(String id, {required bool isActive}) {
    // Needs `employees.update` (RLS) AND `employees.delete` (trigger
    // guard_employee_active_change). `deactivated_at` is set by the database.
    return runSupabase(
      () async {
        final row = await _client
            .from('employees')
            .update({'is_active': isActive})
            .eq('id', id)
            .select(_select)
            .single();
        return _toModel(row);
      },
      singleRowMessage: 'الموظف غير موجود أو ليس لديك صلاحية تغيير حالته.',
    );
  }

  @override
  Future<EmployeeModel> uploadEmployeePhoto(
    String id,
    Uint8List bytes,
    String contentType,
  ) {
    // One fixed path per employee: uploading again replaces the old photo, so
    // nothing is left behind in the bucket.
    final path = '$id/avatar';
    return runSupabase(
      () async {
        await _client.storage
            .from(_photoBucket)
            .uploadBinary(
              path,
              bytes,
              fileOptions: FileOptions(contentType: contentType, upsert: true),
            );
        final row = await _client
            .from('employees')
            .update({'photo_path': path})
            .eq('id', id)
            .select(_select)
            .single();
        return _toModel(row);
      },
      singleRowMessage: 'الموظف غير موجود أو ليس لديك صلاحية تعديله.',
    );
  }
}
