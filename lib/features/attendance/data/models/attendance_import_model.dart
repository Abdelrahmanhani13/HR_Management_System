import 'package:hr_management/features/attendance/domain/entities/attendance_import.dart';

/// Response of the `import_attendance` function:
/// `{ total, inserted, updated, failed, errors: [{ row, national_id, code, reason }] }`.
///
/// `row` is the 1-based position in the array that was sent. Only valid rows
/// are sent, so it is translated back to the row number in the user's file.
class AttendanceImportResultModel extends AttendanceImportResult {
  const AttendanceImportResultModel({
    required super.total,
    required super.inserted,
    super.updated,
    required super.failed,
    required super.issues,
  });

  factory AttendanceImportResultModel.fromJson(
    Map<String, dynamic> json,
    List<AttendanceImportRow> sent,
  ) {
    final errors = json['errors'];
    final issues = <AttendanceImportIssue>[
      if (errors is List)
        for (final e in errors.whereType<Map<dynamic, dynamic>>())
          _issue(e, sent),
    ];
    return AttendanceImportResultModel(
      total: (json['total'] as num?)?.toInt() ?? sent.length,
      inserted: (json['inserted'] as num?)?.toInt() ?? 0,
      updated: (json['updated'] as num?)?.toInt() ?? 0,
      failed: (json['failed'] as num?)?.toInt() ?? issues.length,
      issues: issues,
    );
  }

  static AttendanceImportIssue _issue(
    Map<dynamic, dynamic> e,
    List<AttendanceImportRow> sent,
  ) {
    final position = (e['row'] as num?)?.toInt() ?? 0;
    final index = position - 1;
    final fileRow = index >= 0 && index < sent.length
        ? sent[index].fileRow
        : position;
    return AttendanceImportIssue(
      fileRow: fileRow,
      nationalId: e['national_id'] as String?,
      message: _message(e['code'] as String?, e['reason'] as String?),
    );
  }

  static String _message(String? code, String? reason) {
    switch (code) {
      case 'EMPLOYEE_NOT_FOUND':
        return 'لا يوجد موظف بهذا الرقم القومي.';
      case 'EMPLOYEE_INACTIVE':
        return 'الموظف غير نشط.';
      case 'BEFORE_CONTRACT_DATE':
        return 'التاريخ قبل تاريخ تعاقد الموظف.';
      case 'WEEKLY_OFF_DAY':
        return 'التاريخ يوافق إجازة أسبوعية.';
      case 'OFFICIAL_HOLIDAY':
        return 'التاريخ يوافق إجازة رسمية.';
      case 'DUPLICATE':
        return 'يوجد سجل حضور لهذا الموظف في هذا اليوم بالفعل.';
      case 'CHECKOUT_BEFORE_CHECKIN':
        return 'وقت الانصراف يجب أن يكون بعد وقت الحضور.';
      case 'UPDATE_NOT_ALLOWED':
        return 'السجل موجود بالفعل وليس لديك صلاحية تعديله.';
      case 'DUPLICATE_IN_FILE':
        return 'مكرر داخل الملف (نفس الموظف ونفس اليوم).';
      case 'MISSING_VALUE':
        return 'قيمة مطلوبة ناقصة (التاريخ أو وقت الحضور).';
      case 'INVALID_FORMAT':
        return 'صيغة التاريخ أو الوقت غير صحيحة.';
      default:
        return reason == null || reason.isEmpty
            ? 'تعذر استيراد هذا الصف.'
            : reason;
    }
  }
}
