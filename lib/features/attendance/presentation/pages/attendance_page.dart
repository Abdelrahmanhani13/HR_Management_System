import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/di/injection_container.dart';
import 'package:hr_management/core/widgets/app_assets.dart';
import 'package:hr_management/core/widgets/app_feedback_dialog.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/clock_time.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/core/widgets/content_frame.dart';
import 'package:hr_management/core/widgets/page_header.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/features/attendance/presentation/cubit/attendance_import_cubit.dart';
import 'package:hr_management/features/attendance/presentation/cubit/attendance_list_cubit.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_draft.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_record.dart';
import 'package:hr_management/features/attendance/domain/entities/attendance_row.dart';
import 'package:hr_management/features/attendance/presentation/widgets/attendance_filters.dart';
import 'package:hr_management/features/attendance/presentation/widgets/attendance_import_dialog.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/attendance/presentation/widgets/attendance_table.dart';
import 'package:hr_management/features/attendance/presentation/widgets/attendance_entry_dialog.dart';

/// Needs an [AttendanceListCubit] above it.
class AttendancePage extends StatelessWidget {
  const AttendancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final listCubit = context.read<AttendanceListCubit>();
    return ContentFrame(
      child: RefreshIndicator(
        onRefresh: () => listCubit.load(silent: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PageHeader(
                    title: 'الحضور والانصراف',
                    decorated: true,
                    subtitle: AppFormat.dateLong(DateTime.now()),
                    actions: [
                      OutlinedButton.icon(
                        onPressed: () => _openImport(context),
                        icon: const Icon(Icons.upload_file_outlined),
                        label: const Text('استيراد من ملف'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const AttendanceFilters(),
                  // Visible as soon as the date/range changes and until the
                  // new data arrives, even when old rows are still shown.
                  const _LoadingBar(),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ),
            ),
            const _RecordsSliver(),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
          ],
        ),
      ),
    );
  }
}

/// Import dialog. The list is reloaded afterwards whatever happened, since
/// rows may have been saved even when some failed.
Future<void> _openImport(BuildContext context) async {
  final listCubit = context.read<AttendanceListCubit>();
  final imported = await showDialog<ImportedRange>(
    context: context,
    barrierDismissible: false,
    builder: (_) => BlocProvider(
      create: (_) => sl<AttendanceImportCubit>(),
      child: const AttendanceImportDialog(),
    ),
  );
  if (listCubit.isClosed) return;
  // The imported days are usually not the day on screen (today), so move the
  // list to them; otherwise the new records exist but are not visible.
  if (imported != null) {
    await listCubit.showImported(imported.from, imported.to);
  } else {
    await listCubit.load(silent: true);
  }
}

/// Registers attendance straight from an employee's row. Returns whether it
/// was saved; failures are shown here (with retry).
Future<bool> _registerFromRow(
  BuildContext context,
  AttendanceRow row,
  ClockTime checkIn,
) async {
  final cubit = context.read<AttendanceListCubit>();
  final result = await cubit.saveRecord(
    draft: AttendanceDraft(
      employeeId: row.employeeId,
      date: dateOnly(row.date),
      checkIn: checkIn,
    ),
  );
  if (!context.mounted) return result.isRight();
  return result.fold((failure) {
    AppFeedback.error(
      context,
      failure: failure,
      onRetry: () => _registerFromRow(context, row, checkIn),
    );
    return false;
  }, (_) => true);
}

/// Edit dialog for an existing record. New attendance is registered from the
/// employee's row instead.
Future<void> _openEntry(
  BuildContext context, {
  AttendanceRecord? record,
}) async {
  final cubit = context.read<AttendanceListCubit>();
  DateTime? savedDate;
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => AttendanceEntryDialog(
      employees: cubit.state.employees,
      record: record,
      onSave: (id, draft) {
        savedDate = draft.date;
        return cubit.saveRecord(recordId: id, draft: draft);
      },
    ),
  );
  if (saved == true && context.mounted) {
    final date = savedDate;
    if (date != null) {
      final selectedDate = dateOnly(date);
      final query = cubit.state.query;
      if (selectedDate.isBefore(dateOnly(query.from)) ||
          selectedDate.isAfter(dateOnly(query.to))) {
        await cubit.setRange(selectedDate, selectedDate);
      }
    }
    if (!context.mounted) return;
    await AppFeedback.success(
      context,
      illustration: AppIllustration.successAttendance,
      title: record == null ? 'تم تسجيل الحضور' : 'تم تحديث سجل الحضور',
    );
  }
}

class _LoadingBar extends StatelessWidget {
  const _LoadingBar();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<AttendanceListCubit, AttendanceListState, bool>(
      selector: (state) => state.isLoading,
      builder: (context, loading) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: SizedBox(
          height: 4,
          child: loading
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: const LinearProgressIndicator(minHeight: 4),
                )
              : null,
        ),
      ),
    );
  }
}

class _RecordsSliver extends StatelessWidget {
  const _RecordsSliver();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AttendanceListCubit, AttendanceListState>(
      builder: (context, state) {
        final cubit = context.read<AttendanceListCubit>();
        final failure = state.failure;

        if (state.status == ViewStatus.failure && failure != null) {
          return SliverToBoxAdapter(
            child: ErrorView(failure: failure, onRetry: cubit.load),
          );
        }
        if (state.rows.isEmpty) {
          if (state.status == ViewStatus.initial ||
              state.status == ViewStatus.loading) {
            return const SliverToBoxAdapter(child: LoadingView());
          }
          return SliverToBoxAdapter(
            child: IllustratedEmptyView(
              illustration: AppIllustration.emptyAttendance,
              action: cubit.hasCustomFilters
                  ? OutlinedButton(
                      onPressed: cubit.resetFilters,
                      child: const Text('العودة إلى اليوم'),
                    )
                  : null,
            ),
          );
        }

        final rows = state.rows;
        final recordsById = {for (final r in state.records) r.id: r};
        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusChip(
                      label: 'حاضر ${AppFormat.number(state.presentCount)}',
                      tone: StatusTone.success,
                    ),
                    StatusChip(
                      label: 'متأخر ${AppFormat.number(state.lateCount)}',
                      tone: StatusTone.warning,
                    ),
                    StatusChip(
                      label: 'غائب ${AppFormat.number(state.absentCount)}',
                      tone: StatusTone.danger,
                    ),
                    if (state.absenceHidden)
                      Text(
                        'الغياب يُحسب لفترة حتى '
                        '${AppRulesText.maxDays} يومًا فقط',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              // Old rows stay visible while loading, but are dimmed and not
              // tappable so they are not mistaken for the requested date.
              child: IgnorePointer(
                ignoring: state.isLoading,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: state.isLoading ? 0.45 : 1,
                  child: AttendanceTable(
                    rows: rows,
                    onRegister: (row, time) =>
                        _registerFromRow(context, row, time),
                    onEdit: (row) {
                      final record = recordsById[row.record?.id];
                      if (record != null) _openEntry(context, record: record);
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class AppRulesText {
  AppRulesText._();

  static final String maxDays =
      AppFormat.number(AttendanceRules.maxAbsenceRangeDays);
}
