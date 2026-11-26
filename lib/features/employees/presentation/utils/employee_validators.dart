import 'package:hr_management/core/utils/clock_time.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/utils/validators.dart';
import 'package:hr_management/features/employees/domain/employee_rules.dart';

/// Form validators for the employee form, mirroring the table constraints.
class EmployeeValidators {
  EmployeeValidators._();

  static String? fullName(String? value) =>
      Validators.required(value, 'الاسم الكامل');

  static String? address(String? value) =>
      Validators.required(value, 'العنوان');

  static String? nationality(String? value) =>
      Validators.required(value, 'الجنسية');

  static String? phone(String? value) {
    final missing = Validators.required(value, 'رقم الهاتف');
    if (missing != null) return missing;

    final normalized = EmployeeRules.normalizePhone(value!);
    if (!EmployeeRules.phonePattern.hasMatch(normalized)) {
      return 'أدخل رقم موبايل مصري صحيح (مثال: 01012345678)';
    }
    return null;
  }

  /// [dateOfBirth] and [isMale] are optional: when provided, they are
  /// compared against the data embedded in the national ID.
  static String? nationalId(
    String? value, {
    DateTime? dateOfBirth,
    bool? isMale,
  }) {
    final missing = Validators.required(value, 'الرقم القومي');
    if (missing != null) return missing;

    final nid = EmployeeRules.normalizeNationalId(value!);

    if (!EmployeeRules.nationalIdPattern.hasMatch(nid)) {
      return 'الرقم القومي يجب أن يكون 14 رقمًا ويبدأ بـ 2 أو 3';
    }

    final birth = EmployeeRules.birthDateFromNationalId(nid);
    if (birth == null) return 'تاريخ الميلاد داخل الرقم القومي غير صحيح';
    if (birth.isAfter(DateTime.now())) {
      return 'تاريخ الميلاد داخل الرقم القومي في المستقبل';
    }

    if (!EmployeeRules.isValidGovernorate(nid)) {
      return 'كود المحافظة داخل الرقم القومي غير صحيح';
    }

    if (dateOfBirth != null &&
        (dateOfBirth.year != birth.year ||
            dateOfBirth.month != birth.month ||
            dateOfBirth.day != birth.day)) {
      return 'الرقم القومي لا يطابق تاريخ الميلاد';
    }

    if (isMale != null && EmployeeRules.isMaleFromNationalId(nid) != isMale) {
      return 'الرقم القومي لا يطابق النوع';
    }

    return null;
  }

  static String? salary(String? value) {
    final missing = Validators.required(value, 'الراتب');
    if (missing != null) return missing;
    final parsed = double.tryParse(
      EmployeeRules.normalizeDigits(value!).trim().replaceAll(',', ''),
    );
    if (parsed == null) return 'أدخل رقمًا صحيحًا';
    if (parsed <= EmployeeRules.minExclusiveSalary) {
      return 'يجب أن يكون الراتب أكبر من صفر';
    }
    return null;
  }

  static String? dateOfBirth(DateTime? value) {
    if (value == null) return 'تاريخ الميلاد مطلوب';
    if (value.isAfter(DateTime.now())) {
      return 'تاريخ الميلاد لا يمكن أن يكون في المستقبل';
    }
    return null;
  }

  static String? contractDate(DateTime? value) {
    if (value == null) return 'تاريخ العقد مطلوب';
    if (value.isBefore(EmployeeRules.minContractDate)) {
      return 'لا يمكن أن يسبق ${AppFormat.date(EmployeeRules.minContractDate)}';
    }
    return null;
  }

  static String? time(ClockTime? value, String label) =>
      value == null ? 'حقل $label مطلوب' : null;

  static String? gender(Object? value) =>
      value == null ? 'اختر النوع' : null;

  static String? department(String? value) =>
      value == null ? 'اختر القسم' : null;

  /// Parses a validated salary string.
  static double parseSalary(String value) => double.parse(
        EmployeeRules.normalizeDigits(value).trim().replaceAll(',', ''),
      );
}
