import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/core/widgets/app_card.dart';
import 'package:hr_management/core/widgets/content_frame.dart';
import 'package:hr_management/core/widgets/page_header.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/features/payroll/presentation/cubit/payroll_report_cubit.dart';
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
                      const PageHeader(
                        title: 'الرواتب',
                        decorated: true,
                        subtitle: 'تقرير الرواتب والخصومات حسب الحضور',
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
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ),
                ),
                _PayrollRowsSliver(state: state, onRetry: () => cubit.load()),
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

class _PayrollRowsSliver extends StatelessWidget {
  const _PayrollRowsSliver({required this.state, required this.onRetry});

  final PayrollReportState state;
  final VoidCallback onRetry;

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
    return SliverToBoxAdapter(child: PayrollTable(rows: state.rows));
  }
}
