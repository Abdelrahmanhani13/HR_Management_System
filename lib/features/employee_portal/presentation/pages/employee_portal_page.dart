import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/clock_time.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/widgets/app_card.dart';
import 'package:hr_management/core/widgets/content_frame.dart';
import 'package:hr_management/core/widgets/info_row.dart';
import 'package:hr_management/core/widgets/page_header.dart';
import 'package:hr_management/core/widgets/stat_card.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:hr_management/features/employee_portal/domain/entities/portal_entities.dart';
import 'package:hr_management/features/employee_portal/presentation/cubit/portal_cubit.dart';
import 'package:intl/intl.dart' show DateFormat;

/// Self-service screen for employees: their shift, the month's attendance
/// summary, their attendance days and their own data. Read-only.
class EmployeePortalPage extends StatelessWidget {
  const EmployeePortalPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ContentFrame(
          maxWidth: 900,
          child: BlocBuilder<PortalCubit, PortalState>(
            builder: (context, state) {
              final employee = state.employee;
              if (employee == null) {
                final failure = state.failure;
                if (failure != null) {
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ErrorView(
                        failure: failure,
                        onRetry: context.read<PortalCubit>().load,
                      ),
                      TextButton(
                        onPressed: () => confirmAndSignOut(context),
                        child: const Text('تسجيل الخروج'),
                      ),
                    ],
                  );
                }
                return const LoadingView();
              }
              return RefreshIndicator(
                onRefresh: () => context.read<PortalCubit>().load(silent: true),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    PageHeader(
                      title: 'مرحبًا بك، ${_firstName(employee.fullName)} 👋',
                      subtitle: employee.departmentName,
                      actions: [
                        IconButton.outlined(
                          tooltip: 'تسجيل الخروج',
                          onPressed: () => confirmAndSignOut(context),
                          icon: const Icon(Icons.logout),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _ShiftCard(employee: employee),
                    const SizedBox(height: AppSpacing.md),
                    _MonthBar(state: state),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      height: 4,
                      child: state.isLoading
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
                    const SizedBox(height: AppSpacing.sm),
                    if (state.failure != null) ...[
                      ErrorView(
                        failure: state.failure!,
                        onRetry: context.read<PortalCubit>().load,
                      ),
                    ] else
                      // Old month stays visible while the new one loads, but
                      // dimmed so it is not mistaken for the requested month.
                      IgnorePointer(
                        ignoring: state.isLoading,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 150),
                          opacity: state.isLoading ? 0.45 : 1,
                          child: Column(
                            children: [
                              if (state.summary != null)
                                _SummaryGrid(summary: state.summary!),
                              const SizedBox(height: AppSpacing.md),
                              _DaysCard(
                                days: state.days,
                                scheduledStart: employee.checkInTime,
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                    _MyDataCard(employee: employee),
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  static String _firstName(String full) {
    final parts = full.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? full : parts.first;
  }
}

class _ShiftCard extends StatelessWidget {
  const _ShiftCard({required this.employee});

  final MyEmployee employee;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.schedule_outlined),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'دوامك: ${AppFormat.time(employee.checkInTime)} – '
              '${AppFormat.time(employee.checkOutTime)}',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({required this.state});

  final PortalState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PortalCubit>();
    final label = DateFormat(
      'MMMM yyyy',
    ).format(DateTime(state.year, state.month));
    return Row(
      children: [
        IconButton(
          tooltip: 'الشهر السابق',
          onPressed: cubit.previousMonth,
          icon: const Icon(Icons.chevron_right),
        ),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: 'الشهر التالي',
          onPressed: cubit.canGoNext ? cubit.nextMonth : null,
          icon: const Icon(Icons.chevron_left),
        ),
      ],
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.summary});

  final MyMonthSummary summary;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      StatCard(
        label: 'أيام الحضور',
        value: AppFormat.number(summary.presentDays),
        icon: Icons.check_circle_outline,
        tone: StatusTone.success,
      ),
      StatCard(
        label: 'أيام التأخير',
        value: AppFormat.number(summary.lateDays),
        icon: Icons.watch_later_outlined,
        tone: StatusTone.warning,
      ),
      StatCard(
        label: 'أيام الغياب',
        value: AppFormat.number(summary.absentDays),
        icon: Icons.event_busy_outlined,
        tone: StatusTone.danger,
      ),
      StatCard(
        label: 'أيام العمل',
        value: AppFormat.number(summary.workingDays),
        icon: Icons.calendar_month_outlined,
        tone: StatusTone.info,
        caption: 'حتى أمس',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 640 ? 4 : 2;
        final width =
            (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [for (final t in tiles) SizedBox(width: width, child: t)],
        );
      },
    );
  }
}

class _DaysCard extends StatelessWidget {
  const _DaysCard({required this.days, required this.scheduledStart});

  final List<MyAttendanceDay> days;
  final ClockTime scheduledStart;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (days.isEmpty) {
      return const AppCard(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Center(child: Text('لا توجد سجلات حضور في هذا الشهر.')),
        ),
      );
    }
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        children: [
          for (var i = 0; i < days.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 10,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('EEEE').format(days[i].date),
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          AppFormat.date(days[i].date),
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${AppFormat.time(days[i].checkIn)} → '
                    '${days[i].checkOut == null ? '—' : AppFormat.time(days[i].checkOut!)}',
                    style: textTheme.bodyMedium,
                    textDirection: TextDirection.ltr,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  days[i].isLate(scheduledStart)
                      ? const StatusChip(
                          label: 'متأخر',
                          tone: StatusTone.warning,
                        )
                      : const StatusChip(
                          label: 'في الموعد',
                          tone: StatusTone.success,
                        ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MyDataCard extends StatelessWidget {
  const _MyDataCard({required this.employee});

  final MyEmployee employee;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('بياناتي'),
          InfoRow(label: 'الاسم', value: employee.fullName),
          InfoRow(label: 'النوع', value: employee.genderLabel),
          InfoRow(
            label: 'تاريخ الميلاد',
            value: AppFormat.date(employee.dateOfBirth),
          ),
          InfoRow(label: 'الجنسية', value: employee.nationality),
          InfoRow(label: 'الرقم القومي', value: employee.nationalId),
          InfoRow(label: 'الهاتف', value: employee.phone),
          InfoRow(label: 'العنوان', value: employee.address),
          InfoRow(label: 'القسم', value: employee.departmentName ?? 'غير متاح'),
          InfoRow(
            label: 'تاريخ التعاقد',
            value: AppFormat.date(employee.contractDate),
          ),
        ],
      ),
    );
  }
}
