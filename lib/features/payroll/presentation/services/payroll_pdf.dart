import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:hr_management/features/payroll/domain/entities/payroll_report_row.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Builds and prints the payroll PDFs: one payslip per employee, and the
/// whole month's report.
///
/// Arabic needs an Arabic font inside the PDF. It is read from
/// `assets/fonts/Cairo-Regular.ttf` / `Cairo-Bold.ttf` when those assets
/// exist (works offline); otherwise Cairo is downloaded once through the
/// `printing` package.
abstract final class PayrollPdf {
  static const String currency = 'ج.م';

  static final NumberFormat _money = NumberFormat('#,##0.00', 'en');
  static final NumberFormat _qty = NumberFormat('#,##0.##', 'en');
  static final DateFormat _stamp = DateFormat('yyyy-MM-dd HH:mm', 'en');

  static const PdfColor _ink = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _muted = PdfColor.fromInt(0xFF64748B);
  static const PdfColor _line = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _soft = PdfColor.fromInt(0xFFF1F5F9);
  static const PdfColor _accent = PdfColor.fromInt(0xFF1D4ED8);
  static const PdfColor _danger = PdfColor.fromInt(0xFFB91C1C);

  // ------------------------------------------------------------------ public

  /// Opens the print dialog (which also offers "Save as PDF") for one payslip.
  static Future<void> printPayslip({
    required PayrollReportRow row,
    required String period,
    required String fileSuffix,
  }) async {
    final bytes = await buildPayslip(row: row, period: period);
    await Printing.layoutPdf(
      name: 'payslip-$fileSuffix',
      onLayout: (_) async => bytes,
    );
  }

  /// Opens the print dialog for the whole month's report.
  static Future<void> printReport({
    required List<PayrollReportRow> rows,
    required String period,
    required String fileSuffix,
  }) async {
    final bytes = await buildReport(rows: rows, period: period);
    await Printing.layoutPdf(
      name: 'payroll-$fileSuffix',
      format: PdfPageFormat.a4.landscape,
      onLayout: (_) async => bytes,
    );
  }

  // ------------------------------------------------------------------- fonts

  static ({pw.Font regular, pw.Font bold})? _fontCache;

  static Future<({pw.Font regular, pw.Font bold})> _fonts() async {
    final cached = _fontCache;
    if (cached != null) return cached;
    try {
      final regular = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
      final bold = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
      return _fontCache = (regular: pw.Font.ttf(regular), bold: pw.Font.ttf(bold));
    } catch (_) {
      // Assets not bundled: fall back to Google Fonts (needs internet once).
      return _fontCache = (
        regular: await PdfGoogleFonts.cairoRegular(),
        bold: await PdfGoogleFonts.cairoBold(),
      );
    }
  }

  static Future<pw.Document> _document() async {
    final fonts = await _fonts();
    return pw.Document(
      theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
    );
  }

  // ---------------------------------------------------------------- helpers

  static pw.Widget _rtl(pw.Widget child) =>
      pw.Directionality(textDirection: pw.TextDirection.rtl, child: child);

  /// Text for Arabic content, aligned to the right.
  static pw.Widget _ar(
    String text, {
    double size = 11,
    bool bold = false,
    PdfColor color = _ink,
    pw.TextAlign align = pw.TextAlign.right,
  }) => pw.Text(
    text,
    textAlign: align,
    textDirection: pw.TextDirection.rtl,
    style: pw.TextStyle(
      fontSize: size,
      color: color,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    ),
  );

  /// Text for numbers: always left-to-right so digits do not get reordered.
  static pw.Widget _num(
    String text, {
    double size = 11,
    bool bold = false,
    PdfColor color = _ink,
    pw.TextAlign align = pw.TextAlign.center,
  }) => pw.Text(
    text,
    textAlign: align,
    textDirection: pw.TextDirection.ltr,
    style: pw.TextStyle(
      fontSize: size,
      color: color,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    ),
  );

  static String _m(double v) => _money.format(v);
  static String _q(num v) => _qty.format(v);

  // ----------------------------------------------------------------- payslip

  static Future<Uint8List> buildPayslip({
    required PayrollReportRow row,
    required String period,
  }) async {
    final doc = await _document();

    pw.Widget line(
      String label,
      String value, {
      String? note,
      bool bold = false,
      PdfColor color = _ink,
    }) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.8)),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 5,
            child: _ar(label, bold: bold, color: bold ? color : _ink),
          ),
          pw.Expanded(
            flex: 3,
            child: note == null
                ? pw.SizedBox()
                : _ar(note, size: 9, color: _muted),
          ),
          pw.Expanded(
            flex: 3,
            child: _num(
              value,
              bold: bold,
              color: color,
              align: pw.TextAlign.left,
            ),
          ),
        ],
      ),
    );

    pw.Widget section(String title, List<pw.Widget> children) => pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _line, width: 0.8),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 10),
            decoration: pw.BoxDecoration(
              color: _soft,
              borderRadius: pw.BorderRadius.only(
                topLeft: pw.Radius.circular(6),
                topRight: pw.Radius.circular(6),
              ),
            ),
            child: _ar(title, bold: true, size: 12),
          ),
          ...children,
        ],
      ),
    );

    final totalDeductions = row.lateDeduction + row.absenceDeduction;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => _rtl(
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _ar('قسيمة راتب', size: 22, bold: true, color: _accent),
                        pw.SizedBox(height: 4),
                        _ar(period, size: 12, color: _muted),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 14),
              pw.Divider(color: _ink, thickness: 1.2),
              pw.SizedBox(height: 10),
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: _soft,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      flex: 3,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _ar('الموظف', size: 9, color: _muted),
                          pw.SizedBox(height: 3),
                          _ar(row.fullName, size: 14, bold: true),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      flex: 2,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _ar('القسم', size: 9, color: _muted),
                          pw.SizedBox(height: 3),
                          _ar(row.departmentName ?? 'بدون قسم', size: 12),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
              section('الاستحقاقات', [
                line('الراتب الأساسي', '${_m(row.baseSalary)} $currency'),
                line(
                  'مبلغ الإضافي',
                  '${_m(row.overtimeAmount)} $currency',
                  note: '${_q(row.overtimeHours)} ساعة',
                ),
              ]),
              pw.SizedBox(height: 12),
              section('الخصومات', [
                line(
                  'خصم التأخير',
                  '${_m(row.lateDeduction)} $currency',
                  note: '${_q(row.lateHours)} ساعة',
                ),
                line(
                  'خصم الغياب',
                  '${_m(row.absenceDeduction)} $currency',
                  note: '${_q(row.absentDays)} يوم',
                ),
                line(
                  'إجمالي الخصومات',
                  '${_m(totalDeductions)} $currency',
                  bold: true,
                  color: _danger,
                ),
              ]),
              pw.SizedBox(height: 12),
              section('ملخص الحضور', [
                line('أيام الحضور', _q(row.presentDays)),
                line('أيام الغياب', _q(row.absentDays)),
              ]),
              pw.SizedBox(height: 16),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 14,
                ),
                decoration: pw.BoxDecoration(
                  color: _accent,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: _ar(
                        'صافي الراتب',
                        size: 14,
                        bold: true,
                        color: PdfColors.white,
                      ),
                    ),
                    _num(
                      '${_m(row.netSalary)} $currency',
                      size: 16,
                      bold: true,
                      color: PdfColors.white,
                    ),
                  ],
                ),
              ),
              pw.Spacer(),
              pw.Row(
                children: [
                  pw.Expanded(child: _signature('توقيع الموظف')),
                  pw.SizedBox(width: 40),
                  pw.Expanded(child: _signature('توقيع المسؤول')),
                ],
              ),
              pw.SizedBox(height: 14),
              _ar(
                'تاريخ الطباعة: ${_stamp.format(DateTime.now())}',
                size: 8,
                color: _muted,
              ),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }

  static pw.Widget _signature(String label) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.SizedBox(height: 30),
      pw.Divider(color: _muted, thickness: 0.8),
      _ar(label, size: 10, color: _muted, align: pw.TextAlign.center),
    ],
  );

  // ------------------------------------------------------------------ report

  /// Column widths (flex), in the same right-to-left order as the screen.
  static const List<int> _flex = [5, 2, 1, 1, 2, 2, 2, 2, 2, 2];
  static const List<String> _heads = [
    'الموظف',
    'الأساسي',
    'حضور',
    'غياب',
    'إضافي (س)',
    'تأخير (س)',
    'مبلغ الإضافي',
    'خصم التأخير',
    'خصم الغياب',
    'الصافي',
  ];

  static Future<Uint8List> buildReport({
    required List<PayrollReportRow> rows,
    required String period,
  }) async {
    final doc = await _document();

    pw.Widget cells(
      List<pw.Widget> children, {
      PdfColor? background,
      bool border = true,
    }) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      decoration: pw.BoxDecoration(
        color: background,
        border: border
            ? pw.Border(bottom: pw.BorderSide(color: _line, width: 0.6))
            : null,
      ),
      child: pw.Row(
        children: [
          for (var i = 0; i < children.length; i++)
            pw.Expanded(flex: _flex[i], child: children[i]),
        ],
      ),
    );

    final head = _rtl(
      cells(
        [
          for (var i = 0; i < _heads.length; i++)
            _ar(
              _heads[i],
              size: 9,
              bold: true,
              color: _muted,
              align: i == 0 ? pw.TextAlign.right : pw.TextAlign.center,
            ),
        ],
        background: _soft,
      ),
    );

    pw.Widget body(PayrollReportRow r) => _rtl(
      cells([
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _ar(r.fullName, size: 10, bold: true),
            _ar(r.departmentName ?? 'بدون قسم', size: 8, color: _muted),
          ],
        ),
        _num(_m(r.baseSalary), size: 9),
        _num(_q(r.presentDays), size: 9),
        _num(
          _q(r.absentDays),
          size: 9,
          color: r.absentDays > 0 ? _danger : _ink,
          bold: r.absentDays > 0,
        ),
        _num(_q(r.overtimeHours), size: 9),
        _num(_q(r.lateHours), size: 9),
        _num(_m(r.overtimeAmount), size: 9),
        _num(_m(r.lateDeduction), size: 9),
        _num(_m(r.absenceDeduction), size: 9),
        _num(_m(r.netSalary), size: 9, bold: true, color: _accent),
      ]),
    );

    double sum(double Function(PayrollReportRow r) pick) =>
        rows.fold<double>(0, (total, r) => total + pick(r));

    final totals = _rtl(
      cells(
        [
          _ar('الإجمالي (${_q(rows.length)} موظف)', size: 10, bold: true),
          _num(_m(sum((r) => r.baseSalary)), size: 9, bold: true),
          _num(_q(sum((r) => r.presentDays.toDouble())), size: 9, bold: true),
          _num(_q(sum((r) => r.absentDays.toDouble())), size: 9, bold: true),
          _num(_q(sum((r) => r.overtimeHours)), size: 9, bold: true),
          _num(_q(sum((r) => r.lateHours)), size: 9, bold: true),
          _num(_m(sum((r) => r.overtimeAmount)), size: 9, bold: true),
          _num(_m(sum((r) => r.lateDeduction)), size: 9, bold: true),
          _num(_m(sum((r) => r.absenceDeduction)), size: 9, bold: true),
          _num(_m(sum((r) => r.netSalary)), size: 9, bold: true, color: _accent),
        ],
        background: _soft,
        border: false,
      ),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            if (context.pageNumber == 1) ...[
              _rtl(_ar('تقرير الرواتب', size: 20, bold: true, color: _accent)),
              pw.SizedBox(height: 3),
              _rtl(_ar(period, size: 11, color: _muted)),
              pw.SizedBox(height: 10),
            ],
            head,
          ],
        ),
        footer: (context) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 8),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _num(
                '${context.pageNumber} / ${context.pagesCount}',
                size: 8,
                color: _muted,
              ),
              _num(_stamp.format(DateTime.now()), size: 8, color: _muted),
            ],
          ),
        ),
        build: (context) => [for (final r in rows) body(r), totals],
      ),
    );
    return doc.save();
  }
}
