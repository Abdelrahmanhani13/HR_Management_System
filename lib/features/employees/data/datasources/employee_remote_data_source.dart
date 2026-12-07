import 'dart:typed_data';

import 'package:hr_management/features/employees/data/models/department_model.dart';
import 'package:hr_management/features/employees/data/models/employee_model.dart';
import 'package:hr_management/features/employees/domain/entities/employee_draft.dart';
import 'package:hr_management/features/employees/domain/entities/employee_query.dart';

/// Contract for `employees` and `departments` access.
/// Implementations throw `AppException` subclasses.
abstract class EmployeeRemoteDataSource {
  Future<List<EmployeeModel>> getEmployees(EmployeeQuery query);

  Future<EmployeeModel> getEmployeeById(String id);

  Future<List<DepartmentModel>> getDepartments();

  Future<EmployeeModel> createEmployee(EmployeeDraft draft);

  Future<EmployeeModel> updateEmployee(String id, EmployeeDraft draft);

  Future<EmployeeModel> setEmployeeActive(String id, {required bool isActive});

  /// Stores the photo in the `employee-photos` bucket (replacing any previous
  /// one) and returns the updated employee.
  Future<EmployeeModel> uploadEmployeePhoto(
    String id,
    Uint8List bytes,
    String contentType,
  );
}
