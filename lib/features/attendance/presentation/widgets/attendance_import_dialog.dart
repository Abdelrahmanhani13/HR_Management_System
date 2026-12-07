import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/widgets/inline_banner.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_import.dart';
import 'package:hr_management/features/attendance/presentation/cubit/attendance_import_cubit.dart';

/// Import attendance from an `.xlsx` / `.csv` file: choose file, review what
/// will be imported, confirm, then see the per-row result.
///
/// Needs an [AttendanceImportCubit] above it.
/// First and last day that was actually saved by an import.
typedef ImportedRange = ({DateTime from, DateTime to});

class AttendanceImportDialog extends StatelessWidget {
  const AttendanceImportDialog({super.key});

  static const XTypeGroup _typeGroup = XTypeGroup(
    label: 'Excel / CSV',
    extensions: ['xlsx', 'csv'],
    mimeTypes: [
      'text/csv',
      'text/comma-separated-values',
      'application/csv',
      'application/vnd.ms-excel',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    ],
    uniformTypeIdentifiers: [
      'public.comma-separated-values-text',
      'org.openxmlformats.spreadsheetml.sheet',
    ],
  );

  /// Days of the rows that were saved (valid rows minus the ones the server
  /// rejected); `null` when nothing was saved.
  static ImportedRange? _importedRange(AttendanceImportState state) {
    final preview = state.preview;
    final result = state.result;
    if (preview == null ||
        result == null ||
        result.inserted + result.updated == 0) {
      return null;
    }
    final failed = {for (final i in result.issues) i.fileRow};
    DateTime? from;
    DateTime? to;
    for (final row in preview.rows) {
      if (failed.contains(row.fileRow)) continue;
      if (from == null || row.date.isBefore(from)) from = row.date;
      if (to == null || row.date.isAfter(to)) to = row.date;
    }
    return from == null || to == null ? null : (from: from, to: to);
  }

  Future<void> _pick(BuildContext context) async {
    final cubit = context.read<AttendanceImportCubit>();
    final file = await openFile(acceptedTypeGroups: const [_typeGroup]);
    if (file == null) return;
    Uint8List? bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      bytes = null; // the cubit shows "could not read the file"
    }
    if (cubit.isClosed) return;
    cubit.loadFile(file.name, bytes);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AttendanceImportCubit, AttendanceImportState>(
      builder: (context, state) {
        final busy = state.step == AttendanceImportStep.importing;
        return Dialog(
          insetPadding: const EdgeInsets.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'استيراد الحضور من ملف',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    switch (state.step) {
                      AttendanceImportStep.pick => _PickStep(
                        error: state.fileError,
                        onPick: () => _pick(context),
                        onCancel: () => Navigator.of(context).pop(),
                      ),
                      AttendanceImportStep.preview => _PreviewStep(
                        state: state,
                        onConfirm: () =>
                            context.read<AttendanceImportCubit>().confirm(),
                        onBack: () =>
                            context.read<AttendanceImportCubit>().reset(),
                      ),
                      AttendanceImportStep.importing => const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      AttendanceImportStep.done => _DoneStep(
                        result: state.result!,
                        onClose: () => Navigator.of(context).pop(
                          _importedRange(state),
                        ),
                      ),
                    },
                    if (busy) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'جارٍ حفظ السجلات...',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PickStep extends StatelessWidget {
  const _PickStep({
    required this.error,
    required this.onPick,
    required this.onCancel,
  });

  final String? error;
  final VoidCallback onPick;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          InlineBanner(
            message: error!,
            tone: StatusTone.danger,
            icon: Icons.error_outline,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(
          'اختر ملف xlsx أو csv. أول صف يحتوي أسماء الأعمدة:',
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '• الرقم القومي (14 رقمًا)\n'
          '• التاريخ (مثال: 30/11/2026 أو 2026-11-30)\n'
          '• وقت الحضور (مثال: 09:00)\n'
          '• وقت الانصراف (اختياري)',
          style: textTheme.bodyMedium?.copyWith(color: muted, height: 1.6),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'الصفوف المكررة داخل الملف (نفس الموظف ونفس اليوم) تظهر كأخطاء ولا تُستورد.',
          style: textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(onPressed: onCancel, child: const Text('إلغاء')),
            const SizedBox(width: AppSpacing.sm),
            FilledButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('اختيار ملف'),
            ),
          ],
        ),
      ],
    );
  }
}

class _PreviewStep extends StatelessWidget {
  const _PreviewStep({
    required this.state,
    required this.onConfirm,
    required this.onBack,
  });

  final AttendanceImportState state;
  final VoidCallback onConfirm;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final preview = state.preview!;
    final failure = state.failure;
    final valid = preview.rows.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (failure != null) ...[
          InlineBanner.failure(failure),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(
          preview.fileName,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.start,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StatusChip(
              label: 'صفوف صالحة ${AppFormat.number(valid)}',
              tone: StatusTone.success,
            ),
            if (preview.issues.isNotEmpty)
              StatusChip(
                label: 'صفوف بها أخطاء ${AppFormat.number(preview.issues.length)}',
                tone: StatusTone.danger,
              ),
          ],
        ),
        if (preview.issues.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'الصفوف التي بها أخطاء لن تُستورد:',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          _IssueList(issues: preview.issues),
        ],
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(onPressed: onBack, child: const Text('ملف آخر')),
            const SizedBox(width: AppSpacing.sm),
            FilledButton(
              onPressed: valid == 0 ? null : onConfirm,
              child: Text('استيراد ${AppFormat.number(valid)} سجل'),
            ),
          ],
        ),
      ],
    );
  }
}

class _DoneStep extends StatelessWidget {
  const _DoneStep({required this.result, required this.onClose});

  final AttendanceImportResult result;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StatusChip(
              label: 'تمت إضافة ${AppFormat.number(result.inserted)}',
              tone: StatusTone.success,
            ),
            if (result.updated > 0)
              StatusChip(
                label: 'تم تحديث ${AppFormat.number(result.updated)}',
                tone: StatusTone.success,
              ),
            StatusChip(
              label: 'الإجمالي ${AppFormat.number(result.total)}',
              tone: StatusTone.success,
            ),
            if (result.failed > 0)
              StatusChip(
                label: 'تعذر استيراد ${AppFormat.number(result.failed)}',
                tone: StatusTone.danger,
              ),
          ],
        ),
        if (result.issues.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'الصفوف التي لم تُستورد:',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          _IssueList(issues: result.issues),
        ],
        const SizedBox(height: AppSpacing.lg),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FilledButton(onPressed: onClose, child: const Text('تم')),
        ),
      ],
    );
  }
}

class _IssueList extends StatelessWidget {
  const _IssueList({required this.issues});

  final List<AttendanceImportIssue> issues;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 240),
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: issues.length,
        separatorBuilder: (_, _) => const Divider(height: 12),
        itemBuilder: (context, index) {
          final issue = issues[index];
          final nationalId = issue.nationalId;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'صف ${AppFormat.number(issue.fileRow)}',
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (nationalId != null && nationalId.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Text(
                      nationalId,
                      textDirection: TextDirection.ltr,
                      style: textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ],
              ),
              Text(
                issue.message,
                style: textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          );
        },
      ),
    );
  }
}
