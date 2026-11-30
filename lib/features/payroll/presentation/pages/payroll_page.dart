import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/core/widgets/app_card.dart';
import 'package:hr_management/core/widgets/content_frame.dart';
import 'package:hr_management/core/widgets/page_header.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/features/payroll/domain/entities/payroll_report_row.dart';
import 'package:hr_management/features/payroll/presentation/cubit/payroll_report_cubit.dart';
import 'package:hr_management/features/payroll/presentation/services/payroll_pdf.dart';
import 'package:hr_management/features/payroll/presentation/widgets/payroll_table.dart';

class PayrollPage extends StatelessWidget {
  const PayrollPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PayrollReportCubit, PayrollReportState>(
      builder: (context, state) {
        final cubit = context.read<PayrollReportCubit>();
        final period = MaterialLocalizations.of(
          context,
        ).formatMonthYear(DateTime(state.year, state.month));
        final current = DateTime.now();
        final isCurrentPeriod =
            state.year == current.year && state.month == current.month;

        return ContentFrame(
          child: RefreshIndicator(
            onRefresh: () => cubit.load(silent: true),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PageHeader(
                        title: 'الرواتب',
                        decorated: true,
                        subtitle: 'تقرير الرواتب والخصومات حسب الحضور',
                        actions: [
                          OutlinedButton.icon(
                            onPressed: state.rows.isEmpty || state.status == ViewStatus.loading
                                ? null
                                : () => _run(
                                    context,
                                    () => PayrollPdf.printReport(
                                      rows: state.rows,
                                      period: period,
                                      fileSuffix: _suffix(state),
                                    ),
                                  ),
                            icon: const Icon(Icons.print_outlined),
                            label: const Text('طباعة التقرير'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              tooltip: 'الشهر السابق',
                              onPressed: cubit.previousMonth,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Expanded(
                              child: Text(
                                period,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            IconButton(
                              tooltip: 'الشهر التالي',
                              onPressed: isCurrentPeriod
                                  ? null
                                  : cubit.nextMonth,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                      ),
                      // Shown as soon as the month changes, until the new
                      // report arrives (old rows may still be on screen).
                      SizedBox(
                        height: 4,
                        child: state.status == ViewStatus.loading
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                                child: const LinearProgressIndicator(
                                  minHeight: 4,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ),
                ),
                _PayrollRowsSliver(
                  state: state,
                  onRetry: () => cubit.load(),
                  onPrintSlip: (row) => _run(
                    context,
                    () => PayrollPdf.printPayslip(
                      row: row,
                      period: period,
                      fileSuffix: '${_suffix(state)}-${row.employeeId}',
                    ),
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.xl),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// `2026-11`, used in the PDF file names.
String _suffix(PayrollReportState state) =>
    '${state.year}-${state.month.toString().padLeft(2, '0')}';

/// Runs a PDF action and reports a failure instead of failing silently.
Future<void> _run(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await action();
  } catch (_) {
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('تعذر إنشاء ملف PDF. تأكد من الاتصال بالإنترنت وأعد المحاولة.'),
      ),
    );
  }
}

class _PayrollRowsSliver extends StatelessWidget {
  const _PayrollRowsSliver({
    required this.state,
    required this.onRetry,
    required this.onPrintSlip,
  });

  final PayrollReportState state;
  final VoidCallback onRetry;
  final ValueChanged<PayrollReportRow> onPrintSlip;

  @override
  Widget build(BuildContext context) {
    final failure = state.failure;
    if (state.status == ViewStatus.failure && failure != null) {
      return SliverToBoxAdapter(
        child: ErrorView(failure: failure, onRetry: onRetry),
      );
    }
    if (state.status == ViewStatus.initial ||
        (state.status == ViewStatus.loading && state.rows.isEmpty)) {
      return const SliverToBoxAdapter(child: LoadingView());
    }
    if (state.rows.isEmpty) {
      return const SliverToBoxAdapter(
        child: EmptyView(
          icon: Icons.payments_outlined,
          title: 'لا توجد بيانات رواتب',
          message: 'لا يوجد موظفون مستحقون للعرض خلال هذه الفترة.',
        ),
      );
    }
    // Old rows stay visible while the new month loads, but dimmed and inert
    // so they are not mistaken for the requested month.
    final loading = state.status == ViewStatus.loading;
    return SliverToBoxAdapter(
      child: IgnorePointer(
        ignoring: loading,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: loading ? 0.45 : 1,
          child: PayrollTable(rows: state.rows, onPrintSlip: onPrintSlip),
        ),
      ),
    );
  }
}
