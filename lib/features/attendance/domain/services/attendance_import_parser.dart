import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import 'package:hr_management/core/utils/clock_time.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_import.dart';

/// The file cannot be used at all (wrong type, unreadable, missing columns).
class AttendanceImportFileException implements Exception {
  const AttendanceImportFileException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads an `.xlsx` / `.csv` attendance file and normalizes every row to what
/// `import_attendance` expects (`national_id`, `date`, `check_in`, `check_out`).
///
/// Required columns (first non-empty row = headers, Arabic or English names):
/// national id, date, check-in. Check-out is optional.
/// Dates are read day-first (`30/11/2026`) unless they start with the year.
abstract final class AttendanceImportParser {
  /// Same limit as the `import_attendance` function.
  static const int maxRows = 5000;

  static AttendanceImportPreview parse({
    required String fileName,
    required Uint8List bytes,
  }) {
    final dot = fileName.lastIndexOf('.');
    final ext = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
    final List<List<Object?>> table;
    switch (ext) {
      case 'csv':
        table = _readCsv(bytes);
      case 'xlsx':
        table = _readXlsx(bytes);
      default:
        throw const AttendanceImportFileException(
          'نوع الملف غير مدعوم. اختر ملف xlsx أو csv.',
        );
    }
    return _build(fileName, table);
  }

  // ---------------------------------------------------------------- readers

  static List<List<Object?>> _readCsv(Uint8List bytes) {
    var text = utf8.decode(bytes, allowMalformed: true);
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    text = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    final firstLine = text
        .split('\n')
        .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
    return _parseCsv(text, _detectDelimiter(firstLine));
  }

  /// Excel in Arabic regions saves CSV with `;`, others with `,` or tabs.
  static String _detectDelimiter(String line) {
    final commas = ','.allMatches(line).length;
    final semicolons = ';'.allMatches(line).length;
    final tabs = '\t'.allMatches(line).length;
    if (semicolons > commas && semicolons >= tabs) return ';';
    if (tabs > commas && tabs > semicolons) return '\t';
    return ',';
  }

  /// Minimal RFC 4180 reader: quoted fields, doubled quotes, newlines inside
  /// quotes. [text] must already use `\n` line endings.
  static List<List<Object?>> _parseCsv(String text, String delimiter) {
    final rows = <List<Object?>>[];
    var row = <Object?>[];
    final field = StringBuffer();
    var inQuotes = false;

    void endField() {
      row.add(field.toString());
      field.clear();
    }

    void endRow() {
      endField();
      rows.add(row);
      row = <Object?>[];
    }

    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(ch);
        }
      } else if (ch == '"') {
        inQuotes = true;
      } else if (ch == delimiter) {
        endField();
      } else if (ch == '\n') {
        endRow();
      } else {
        field.write(ch);
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) endRow();
    return rows;
  }

  /// Reads the first worksheet of an `.xlsx` (a zip of XML files). Numbers
  /// come back as `int` / `double`, everything else as text; dates and times
  /// stored as Excel serial numbers are converted by [_parseDate] /
  /// [_parseTime].
  static List<List<Object?>> _readXlsx(Uint8List bytes) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);

      String? read(String name) {
        for (final f in archive.files) {
          if (f.name == name) {
            return utf8.decode((f.content as List).cast<int>());
          }
        }
        return null;
      }

      final sheetNames =
          archive.files
              .map((f) => f.name)
              .where(
                (n) =>
                    n.startsWith('xl/worksheets/sheet') && n.endsWith('.xml'),
              )
              .toList()
            ..sort();
      if (sheetNames.isEmpty) {
        throw const AttendanceImportFileException('الملف لا يحتوي على أوراق.');
      }
      final sheetXml = read(
        sheetNames.contains('xl/worksheets/sheet1.xml')
            ? 'xl/worksheets/sheet1.xml'
            : sheetNames.first,
      )!;

      final shared = <String>[];
      final sharedXml = read('xl/sharedStrings.xml');
      if (sharedXml != null) {
        for (final si in XmlDocument.parse(sharedXml).findAllElements('si')) {
          final b = StringBuffer();
          for (final child in si.childElements) {
            if (child.name.local == 't') {
              b.write(child.innerText);
            } else if (child.name.local == 'r') {
              for (final t in child.childElements) {
                if (t.name.local == 't') b.write(t.innerText);
              }
            }
          }
          shared.add(b.toString());
        }
      }

      final table = <List<Object?>>[];
      for (final rowEl in XmlDocument.parse(sheetXml).findAllElements('row')) {
        final rowIndex = int.tryParse(rowEl.getAttribute('r') ?? '');
        if (rowIndex != null) {
          while (table.length < rowIndex - 1) {
            table.add(<Object?>[]);
          }
        }
        final cells = <Object?>[];
        var next = 0;
        for (final c in rowEl.findElements('c')) {
          final col = _columnIndex(c.getAttribute('r')) ?? next;
          while (cells.length < col) {
            cells.add(null);
          }
          cells.add(_xlsxCell(c, shared));
          next = col + 1;
        }
        table.add(cells);
      }
      return table;
    } on AttendanceImportFileException {
      rethrow;
    } catch (_) {
      throw const AttendanceImportFileException(
        'تعذر قراءة ملف Excel. تأكد أنه بصيغة xlsx وغير تالف.',
      );
    }
  }

  /// `C5` -> 2 (zero-based column).
  static int? _columnIndex(String? ref) {
    if (ref == null) return null;
    var n = 0;
    var any = false;
    for (final unit in ref.codeUnits) {
      if (unit >= 65 && unit <= 90) {
        n = n * 26 + (unit - 64);
        any = true;
      } else {
        break;
      }
    }
    return any ? n - 1 : null;
  }

  static Object? _xlsxCell(XmlElement c, List<String> shared) {
    final type = c.getAttribute('t');
    if (type == 'inlineStr') {
      return c.findAllElements('t').map((t) => t.innerText).join();
    }
    final raw = c.getElement('v')?.innerText;
    if (raw == null || raw.isEmpty) return null;
    switch (type) {
      case 's':
        final i = int.tryParse(raw);
        return i != null && i >= 0 && i < shared.length ? shared[i] : null;
      case 'str':
      case 'e':
        return raw;
      case 'b':
        return raw == '1' ? 'TRUE' : 'FALSE';
      default:
        return int.tryParse(raw) ?? double.tryParse(raw) ?? raw;
    }
  }

  // ---------------------------------------------------------------- headers

  static final Set<String> _idAliases = _aliases([
    'national_id',
    'nationalid',
    'national id',
    'nid',
    'الرقم القومي',
    'رقم قومي',
    'الرقم القومى',
    'القومي',
  ]);
  static final Set<String> _dateAliases = _aliases([
    'date',
    'attendance_date',
    'attendance date',
    'التاريخ',
    'تاريخ',
    'اليوم',
  ]);
  static final Set<String> _checkInAliases = _aliases([
    'check_in',
    'checkin',
    'check in',
    'time in',
    'in',
    'وقت الحضور',
    'الحضور',
    'حضور',
    'وقت الدخول',
    'الدخول',
    'دخول',
  ]);
  static final Set<String> _checkOutAliases = _aliases([
    'check_out',
    'checkout',
    'check out',
    'time out',
    'out',
    'وقت الانصراف',
    'الانصراف',
    'انصراف',
    'وقت الخروج',
    'الخروج',
    'خروج',
  ]);

  static Set<String> _aliases(List<String> raw) => raw.map(_norm).toSet();

  static String _norm(Object? v) => '${v ?? ''}'
      .replaceAll(RegExp('[\u200E\u200F\u202A-\u202E\u064B-\u065F\u0640]'), '')
      .toLowerCase()
      .replaceAll(RegExp(r'[\s_\-.]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');

  // ------------------------------------------------------------------ rows

  static AttendanceImportPreview _build(
    String fileName,
    List<List<Object?>> table,
  ) {
    final headerIndex = table.indexWhere((r) => !_isBlankRow(r));
    if (headerIndex < 0) {
      throw const AttendanceImportFileException('الملف فارغ.');
    }

    int? idCol;
    int? dateCol;
    int? inCol;
    int? outCol;
    final header = table[headerIndex];
    for (var i = 0; i < header.length; i++) {
      final key = _norm(header[i]);
      if (key.isEmpty) continue;
      if (idCol == null && _idAliases.contains(key)) {
        idCol = i;
      } else if (dateCol == null && _dateAliases.contains(key)) {
        dateCol = i;
      } else if (inCol == null && _checkInAliases.contains(key)) {
        inCol = i;
      } else if (outCol == null && _checkOutAliases.contains(key)) {
        outCol = i;
      }
    }

    final missing = <String>[
      if (idCol == null) 'الرقم القومي',
      if (dateCol == null) 'التاريخ',
      if (inCol == null) 'وقت الحضور',
    ];
    if (missing.isNotEmpty) {
      throw AttendanceImportFileException(
        'أعمدة مطلوبة غير موجودة: ${missing.join('، ')}. '
        'تأكد أن أول صف يحتوي أسماء الأعمدة، وأن ملف csv محفوظ بترميز UTF-8.',
      );
    }

    final rows = <AttendanceImportRow>[];
    final issues = <AttendanceImportIssue>[];
    var total = 0;

    for (var i = headerIndex + 1; i < table.length; i++) {
      final raw = table[i];
      if (_isBlankRow(raw)) continue;
      total++;
      final fileRow = i + 1;

      final idText = _asText(_at(raw, idCol!));
      AttendanceImportIssue issue(String message) => AttendanceImportIssue(
        fileRow: fileRow,
        nationalId: idText.isEmpty ? null : idText,
        message: message,
      );

      final nationalId = idText.replaceAll(RegExp(r"[\s'’]"), '');
      if (!RegExp(r'^\d{14}$').hasMatch(nationalId)) {
        issues.add(issue('الرقم القومي يجب أن يكون 14 رقمًا.'));
        continue;
      }

      final date = _parseDate(_at(raw, dateCol!));
      if (date == null) {
        issues.add(issue('التاريخ غير صحيح أو ناقص.'));
        continue;
      }

      final checkIn = _parseTime(_at(raw, inCol!));
      if (checkIn == null) {
        issues.add(issue('وقت الحضور غير صحيح أو ناقص.'));
        continue;
      }

      ClockTime? checkOut;
      final outRaw = outCol == null ? null : _at(raw, outCol);
      if (!_isBlank(outRaw)) {
        checkOut = _parseTime(outRaw);
        if (checkOut == null) {
          issues.add(issue('وقت الانصراف غير صحيح.'));
          continue;
        }
        if (!checkOut.isAfter(checkIn)) {
          issues.add(issue('وقت الانصراف يجب أن يكون بعد وقت الحضور.'));
          continue;
        }
      }

      rows.add(
        AttendanceImportRow(
          fileRow: fileRow,
          nationalId: nationalId,
          date: date,
          checkIn: checkIn,
          checkOut: checkOut,
        ),
      );
    }

    final unique = _rejectDuplicates(rows, issues);
    issues.sort((a, b) => a.fileRow.compareTo(b.fileRow));

    if (total == 0) {
      throw const AttendanceImportFileException(
        'الملف لا يحتوي على صفوف بيانات.',
      );
    }
    if (total > maxRows) {
      throw const AttendanceImportFileException(
        'الملف يحتوي أكثر من 5000 صف. قسّمه إلى أكثر من ملف.',
      );
    }

    return AttendanceImportPreview(
      fileName: fileName,
      totalRows: total,
      rows: unique,
      issues: issues,
    );
  }

  /// The same employee on the same day more than once is ambiguous, so every
  /// one of those rows is rejected (none is silently preferred) and each
  /// issue names the other rows involved. Existing database records are not
  /// a problem: the server updates them.
  static List<AttendanceImportRow> _rejectDuplicates(
    List<AttendanceImportRow> rows,
    List<AttendanceImportIssue> issues,
  ) {
    final groups = <String, List<AttendanceImportRow>>{};
    for (final r in rows) {
      final key =
          '${r.nationalId}|${r.date.year}-${r.date.month}-${r.date.day}';
      groups.putIfAbsent(key, () => []).add(r);
    }
    final rejected = <int>{};
    for (final group in groups.values) {
      if (group.length < 2) continue;
      for (final r in group) {
        final others = group
            .where((o) => o.fileRow != r.fileRow)
            .map((o) => o.fileRow)
            .join('، ');
        rejected.add(r.fileRow);
        issues.add(
          AttendanceImportIssue(
            fileRow: r.fileRow,
            nationalId: r.nationalId,
            message:
                'مكرر داخل الملف (نفس الموظف ونفس اليوم) مع الصفوف: $others.',
          ),
        );
      }
    }
    return [
      for (final r in rows)
        if (!rejected.contains(r.fileRow)) r,
    ];
  }

  static Object? _at(List<Object?> row, int col) =>
      col < row.length ? row[col] : null;

  static bool _isBlank(Object? v) =>
      v == null || (v is String && v.trim().isEmpty);

  static bool _isBlankRow(List<Object?> row) => row.every(_isBlank);

  // ---------------------------------------------------------------- values

  static String _asText(Object? v) {
    if (v == null) return '';
    if (v is int) return v.toString();
    if (v is double) {
      return v == v.truncateToDouble() ? v.toStringAsFixed(0) : v.toString();
    }
    return _westernDigits(v.toString()).trim();
  }

  /// Arabic-Indic (٠-٩) and Persian (۰-۹) digits to 0-9.
  static String _westernDigits(String s) {
    final b = StringBuffer();
    for (final unit in s.runes) {
      if (unit >= 0x0660 && unit <= 0x0669) {
        b.writeCharCode(unit - 0x0660 + 0x30);
      } else if (unit >= 0x06F0 && unit <= 0x06F9) {
        b.writeCharCode(unit - 0x06F0 + 0x30);
      } else {
        b.writeCharCode(unit);
      }
    }
    return b.toString();
  }

  static DateTime? _validDate(int y, int m, int d) {
    if (y < 2000 || y > 2100) return null;
    final dt = DateTime(y, m, d);
    return dt.year == y && dt.month == m && dt.day == d ? dt : null;
  }

  static DateTime? _parseDate(Object? v) {
    if (v == null) return null;
    if (v is DateTime) return DateTime(v.year, v.month, v.day);
    if (v is num) {
      // Excel serial date (a date cell that was not formatted as a date).
      if (v >= 36526 && v <= 73415) {
        // Do the day arithmetic in UTC: a local DateTime(1899, ...) plus
        // N * 24h drifts by the zone's historical offset (e.g. Africa/Cairo
        // LMT +2:05) and lands on 23:54 of the PREVIOUS day.
        final utc = DateTime.utc(1899, 12, 30).add(Duration(days: v.floor()));
        return DateTime(utc.year, utc.month, utc.day);
      }
      return null;
    }
    if (v is! String) return null;

    final s = _westernDigits(v).trim();
    // A date cell exported as plain digits (e.g. "46363").
    if (RegExp(r'^\d{5}(\.\d+)?$').hasMatch(s)) {
      return _parseDate(double.parse(s));
    }
    final yearFirst = RegExp(
      r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[ T].*)?$',
    ).firstMatch(s);
    if (yearFirst != null) {
      return _validDate(
        int.parse(yearFirst.group(1)!),
        int.parse(yearFirst.group(2)!),
        int.parse(yearFirst.group(3)!),
      );
    }
    final dayFirst = RegExp(
      r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})(?:[ T].*)?$',
    ).firstMatch(s);
    if (dayFirst != null) {
      return _validDate(
        int.parse(dayFirst.group(3)!),
        int.parse(dayFirst.group(2)!),
        int.parse(dayFirst.group(1)!),
      );
    }
    return null;
  }

  static ClockTime? _parseTime(Object? v) {
    if (v == null) return null;
    if (v is ClockTime) return v;
    if (v is DateTime) return ClockTime.fromDateTime(v);
    if (v is num) {
      // Excel stores a time as a fraction of a day (0.375 = 09:00).
      if (v < 0) return null;
      if (v >= 1 && v == v.floorToDouble()) return null;
      final fraction = v - v.floorToDouble();
      final seconds = (fraction * 86400).round() % 86400;
      return ClockTime(seconds ~/ 3600, (seconds % 3600) ~/ 60, seconds % 60);
    }
    if (v is! String) return null;

    final s = _westernDigits(v)
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^\d{1,4}[-/]\d{1,2}[-/]\d{1,4}[ t]+'), '')
        .replaceAll('.', ':')
        .replaceAllMapped(RegExp(r'([ap]):m:?'), (g) => '${g[1]}m');
    final m = RegExp(
      r'^(\d{1,2})(?::(\d{2}))?(?::(\d{2}))?\s*(.*)$',
    ).firstMatch(s);
    if (m == null) return null;

    var hour = int.parse(m.group(1)!);
    final minute = m.group(2) == null ? 0 : int.parse(m.group(2)!);
    final second = m.group(3) == null ? 0 : int.parse(m.group(3)!);
    final suffix = m.group(4)!.trim();
    // "8" alone is ambiguous; an hour without minutes needs AM/PM.
    if (m.group(2) == null && suffix.isEmpty) return null;

    if (suffix.isNotEmpty) {
      final isPm = suffix.startsWith('p') || suffix.startsWith('م');
      final isAm = suffix.startsWith('a') || suffix.startsWith('ص');
      if (!isPm && !isAm) return null;
      if (hour < 1 || hour > 12) return null;
      if (isPm && hour < 12) hour += 12;
      if (isAm && hour == 12) hour = 0;
    }

    if (hour > 23 || minute > 59 || second > 59) return null;
    return ClockTime(hour, minute, second);
  }
}
