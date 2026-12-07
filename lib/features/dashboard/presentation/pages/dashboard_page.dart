import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:hr_management/core/router/app_routes.dart';
import 'package:hr_management/core/theme/app_colors.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/utils/responsive.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/core/widgets/adaptive_grid.dart';
import 'package:hr_management/core/widgets/app_assets.dart';
import 'package:hr_management/core/widgets/app_card.dart';
import 'package:hr_management/core/widgets/brand_panel.dart';
import 'package:hr_management/core/widgets/content_frame.dart';
import 'package:hr_management/core/widgets/donut_chart.dart';
import 'package:hr_management/core/widgets/skeleton.dart';
import 'package:hr_management/core/widgets/stat_card.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:hr_management/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:hr_management/features/profile/presentation/cubit/profile_cubit.dart';

/// Every figure on this page comes from [DashboardSummary] (derived from the
/// `employees` and `attendance` tables). Nothing here is mocked or hardcoded.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Shows the user's name (never the email). Until the profile has loaded,
    // or when it has no name, a generic greeting is shown.
    final name = context.select<ProfileCubit, String?>(
      (c) => c.state.profile?.displayName,
    );
    return ContentFrame(
      maxWidth: 1180,
      child: RefreshIndicator(
        onRefresh: () => context.read<DashboardCubit>().load(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _WelcomeHero(name: name),
            const SizedBox(height: AppSpacing.md),
            BlocBuilder<DashboardCubit, DashboardState>(
              builder: (context, state) {
                final summary = state.summary;
                final failure = state.failure;
                if (summary == null) {
                  if (state.status == ViewStatus.failure && failure != null) {
                    return ErrorView(
                      failure: failure,
                      onRetry: context.read<DashboardCubit>().load,
                    );
                  }
                  return const _DashboardSkeleton();
                }
                return _SummaryBody(summary: summary);
              },
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }
}

/// Welcome banner on the dark brand artwork, with the primary shortcuts. White text sits on the navy side of the gradient so it
/// stays readable.
class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({this.name});

  /// The user's display name; `null` or blank shows a generic greeting.
  final String? name;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final trimmed = name?.trim();
    final greeting = trimmed == null || trimmed.isEmpty
        ? 'مرحبًا بك 👋'
        : 'مرحبًا بك، $trimmed 👋';
    final compact = Responsive.isCompact(context);

    return BrandPanel(
      image: AppAssets.heroDarkWaves,
      dark: true,
      padding: EdgeInsets.all(compact ? AppSpacing.md : AppSpacing.lg + 4),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              greeting,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.navy,
                  ),
                  onPressed: () => context.push(AppRoutes.employeeNew),
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                  label: const Text('إضافة موظف'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.55),
                      width: 1.2,
                    ),
                  ),
                  onPressed: () => context.go(AppRoutes.attendance),
                  icon: const Icon(Icons.fingerprint, size: 18),
                  label: const Text('إدارة الحضور'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.55),
                      width: 1.2,
                    ),
                  ),
                  onPressed: () => context.go(AppRoutes.payroll),
                  icon: const Icon(Icons.payments_outlined, size: 18),
                  label: const Text('تقرير الرواتب'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryBody extends StatelessWidget {
  const _SummaryBody({required this.summary});

  final DashboardSummary summary;

  /// Whole-number percentage of [part] in [whole]; `0` when there is no whole.
  String _percent(int part, int whole) {
    if (whole <= 0) return '${AppFormat.number(0)}%';
    final value = ((part / whole) * 100).round().clamp(0, 100);
    return '${AppFormat.number(value)}%';
  }

  @override
  Widget build(BuildContext context) {
    final compact = Responsive.isCompact(context);
    final active = summary.activeEmployees;
    final gap = compact ? 12.0 : 16.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading('نظرة على اليوم'),
        AdaptiveGrid(
          minItemWidth: compact ? 136 : 190,
          spacing: gap,
          children: [
            StatCard(
              label: 'الموظفون النشطون',
              value: AppFormat.number(summary.activeEmployees),
              icon: Icons.groups_outlined,
              tone: StatusTone.info,
              caption: 'من إجمالي ${AppFormat.number(summary.totalEmployees)}',
            ),
            StatCard(
              label: 'سجّلوا الحضور',
              value: AppFormat.number(summary.checkedInToday),
              icon: Icons.login,
              tone: StatusTone.success,
              caption: '${_percent(summary.checkedInToday, active)} من النشطين',
            ),
            StatCard(
              label: 'حالات التأخير',
              value: AppFormat.number(summary.lateToday),
              icon: Icons.alarm,
              tone: StatusTone.warning,
              caption:
                  '${_percent(summary.lateToday, summary.checkedInToday)} '
                  'ممن حضروا',
            ),
            StatCard(
              label: 'لم يسجّلوا الحضور',
              value: AppFormat.number(summary.notCheckedIn),
              icon: Icons.hourglass_empty,
              tone: StatusTone.danger,
              caption: '${_percent(summary.notCheckedIn, active)} من النشطين',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AdaptiveGrid(
          minItemWidth: 340,
          spacing: gap,
          children: [
            _AttendanceBreakdown(summary: summary, percent: _percent),
            _WorkforceStatus(summary: summary),
          ],
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
          color: AppColors.navy,
        ),
      ),
    );
  }
}

/// Donut of today's active employees: on time, late, not yet checked in.
class _AttendanceBreakdown extends StatelessWidget {
  const _AttendanceBreakdown({required this.summary, required this.percent});

  final DashboardSummary summary;
  final String Function(int part, int whole) percent;

  @override
  Widget build(BuildContext context) {
    final onTime = summary.checkedInToday - summary.lateToday;
    final segments = [
      DonutSegment(
        label: 'في الموعد',
        value: onTime < 0 ? 0 : onTime,
        color: AppColors.chartOnTime,
      ),
      DonutSegment(
        label: 'متأخرون',
        value: summary.lateToday,
        color: AppColors.chartLate,
      ),
      DonutSegment(
        label: 'لم يسجّلوا',
        value: summary.notCheckedIn,
        color: AppColors.chartAbsent,
      ),
    ];
    final total = segments.fold<int>(0, (sum, s) => sum + s.value);
    final semantic =
        'توزيع الحضور اليوم: ${[for (final s in segments) '${s.label} ${AppFormat.number(s.value)}'].join('، ')}';

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle(
            title: 'توزيع الحضور اليوم',
            subtitle: 'حسب الموظفين النشطين',
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.md,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DonutChart(
                segments: segments,
                size: 156,
                centerValue: percent(summary.checkedInToday, summary.activeEmployees),
                centerLabel: 'نسبة الحضور',
                semanticLabel: semantic,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 160, maxWidth: 260),
                child: Column(
                  children: [
                    for (final s in segments)
                      _LegendRow(
                        color: s.color,
                        label: s.label,
                        value: AppFormat.number(s.value),
                        share: percent(s.value, total),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.value,
    required this.share,
  });

  final Color color;
  final String label;
  final String value;
  final String share;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: textTheme.bodyMedium)),
          Text(
            value,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            child: Text(
              share,
              textAlign: TextAlign.end,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Where the workforce stands right now, as bars relative to the headcount.
class _WorkforceStatus extends StatelessWidget {
  const _WorkforceStatus({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final total = summary.totalEmployees;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle(
            title: 'حالة القوى العاملة',
            subtitle: 'من إجمالي الموظفين',
          ),
          const SizedBox(height: AppSpacing.md),
          _MetricBar(
            label: 'يعملون الآن',
            value: summary.currentlyWorking,
            total: total,
            color: AppColors.chartOnTime,
          ),
          _MetricBar(
            label: 'أنهوا دوامهم اليوم',
            value: summary.checkedOutToday,
            total: total,
            color: AppColors.primary,
          ),
          _MetricBar(
            label: 'موظفون نشطون',
            value: summary.activeEmployees,
            total: total,
            color: AppColors.navy,
          ),
          _MetricBar(
            label: 'موظفون غير نشطين',
            value: summary.inactiveEmployees,
            total: total,
            color: AppColors.textMuted,
          ),
        ],
      ),
    );
  }
}

class _MetricBar extends StatelessWidget {
  const _MetricBar({
    required this.label,
    required this.value,
    required this.total,
    required this.color,
  });

  final String label;
  final int value;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final ratio = total <= 0 ? 0.0 : (value / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: textTheme.bodyMedium)),
              Text(
                AppFormat.number(value),
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.surfaceMuted,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        Text(
          subtitle,
          style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

/// Loading placeholder with the same structure as the loaded dashboard, so
/// nothing jumps when the data arrives.
class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    final compact = Responsive.isCompact(context);
    final gap = compact ? 12.0 : 16.0;
    Widget card(double height) => AppCard(
      child: SizedBox(
        height: height,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Skeleton(width: 46, height: 46),
            SizedBox(height: 12),
            Skeleton(width: 80, height: 18),
            SizedBox(height: 8),
            Skeleton(width: 120, height: 12),
          ],
        ),
      ),
    );
    return Semantics(
      label: 'جارٍ التحميل',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdaptiveGrid(
            minItemWidth: compact ? 136 : 190,
            spacing: gap,
            children: [for (var i = 0; i < 4; i++) card(104)],
          ),
          const SizedBox(height: AppSpacing.md),
          AdaptiveGrid(
            minItemWidth: 340,
            spacing: gap,
            children: [card(190), card(190)],
          ),
        ],
      ),
    );
  }
}
