import 'package:equatable/equatable.dart';
import 'package:hr_management/core/utils/clock_time.dart';

/// One valid, normalized row of the import file, ready for `import_attendance`.
class AttendanceImportRow extends Equatable {
  const AttendanceImportRow({
    required this.fileRow,
    required this.nationalId,
    required this.date,
    required this.checkIn,
    this.checkOut,
  });

  /// 1-based row number in the file (the header row is row 1 in Excel).
  final int fileRow;
  final String nationalId;
  final DateTime date;
  final ClockTime checkIn;
  final ClockTime? checkOut;

  @override
  List<Object?> get props => [fileRow, nationalId, date, checkIn, checkOut];
}

/// A row that was rejected, either locally while reading the file or by the
/// server. [message] is Arabic and safe to show.
class AttendanceImportIssue extends Equatable {
  const AttendanceImportIssue({
    required this.fileRow,
    required this.message,
    this.nationalId,
  });

  final int fileRow;
  final String? nationalId;
  final String message;

  @override
  List<Object?> get props => [fileRow, nationalId, message];
}

/// What the file contains, before anything is sent to the server.
class AttendanceImportPreview extends Equatable {
  const AttendanceImportPreview({
    required this.fileName,
    required this.totalRows,
    required this.rows,
    required this.issues,
  });

  final String fileName;

  /// Non-empty data rows in the file.
  final int totalRows;
  final List<AttendanceImportRow> rows;
  final List<AttendanceImportIssue> issues;

  @override
  List<Object?> get props => [fileName, totalRows, rows, issues];
}

/// Outcome of `import_attendance`. Valid rows are saved even when others fail.
class AttendanceImportResult extends Equatable {
  const AttendanceImportResult({
    required this.total,
    required this.inserted,
    this.updated = 0,
    required this.failed,
    required this.issues,
  });

  final int total;
  final int inserted;

  /// Existing records that were overwritten (employee + date matched).
  final int updated;
  final int failed;
  final List<AttendanceImportIssue> issues;

  @override
  List<Object?> get props => [total, inserted, updated, failed, issues];
}
