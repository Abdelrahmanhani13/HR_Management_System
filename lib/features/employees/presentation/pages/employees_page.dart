import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:hr_management/core/router/app_routes.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/utils/responsive.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/core/widgets/app_assets.dart';
import 'package:hr_management/core/widgets/app_feedback_dialog.dart';
import 'package:hr_management/core/widgets/feedback.dart';
import 'package:hr_management/core/widgets/content_frame.dart';
import 'package:hr_management/core/widgets/page_header.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/features/employees/domain/entities/employee.dart';
import 'package:hr_management/features/employees/presentation/cubit/employees_cubit.dart';
import 'package:hr_management/features/employees/presentation/widgets/employee_filters.dart';
import 'package:hr_management/features/employees/presentation/widgets/employees_table.dart';

class EmployeesPage extends StatelessWidget {
  const EmployeesPage({super.key});

  Future<void> _openDetails(BuildContext context, String id) async {
    final cubit = context.read<EmployeesCubit>();
    await context.push<bool>(AppRoutes.employeeDetails(id));
    // The employee may have been edited or deactivated meanwhile.
    if (!cubit.isClosed) await cubit.load(silent: true);
  }

  Future<void> _openEdit(BuildContext context, String id) async {
    final cubit = context.read<EmployeesCubit>();
    // Straight to the edit form, not the details screen.
    await context.push<bool>(AppRoutes.employeeEdit(id));
    if (!cubit.isClosed) await cubit.load(silent: true);
  }

  Future<void> _toggleActive(
    BuildContext context,
    Employee employee, {
    required bool isActive,
  }) async {
    final cubit = context.read<EmployeesCubit>();
    // Deactivating asks first (same as the details screen); activating does not.
    if (!isActive) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'إيقاف الموظف؟',
        message:
            'سيتم تغيير حالة ${employee.fullName} إلى غير نشط. '
            'يمكنك إعادة تفعيله لاحقًا.',
        confirmLabel: 'إيقاف',
        destructive: true,
      );
      if (!confirmed) return;
    }
    await cubit.setEmployeeActive(employee, isActive: isActive);
  }

  Future<void> _openCreate(BuildContext context) async {
    final cubit = context.read<EmployeesCubit>();
    final created = await context.push<bool>(AppRoutes.employeeNew);
    if (created == true && !cubit.isClosed) await cubit.load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final compact = Responsive.isCompact(context);
    return BlocListener<EmployeesCubit, EmployeesState>(
      listenWhen: (p, c) => p.actionEpoch != c.actionEpoch,
      listener: (context, state) => AppFeedback.error(
        context,
        failure: state.actionFailure,
      ),
      child: ContentFrame(
      child: Column(
        children: [
          BlocBuilder<EmployeesCubit, EmployeesState>(
            buildWhen: (p, c) =>
                p.status != c.status ||
                p.employees.length != c.employees.length,
            builder: (context, state) {
              final count = state.employees.length;
              return PageHeader(
                title: 'الموظفون',
                decorated: true,
                subtitle: state.status == ViewStatus.success
                    ? '${AppFormat.number(count)} موظف'
                    : null,
                actions: [
                  if (compact)
                    IconButton.filled(
                      tooltip: 'إضافة موظف',
                      onPressed: () => _openCreate(context),
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                    )
                  else
                    FilledButton.icon(
                      onPressed: () => _openCreate(context),
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                      label: const Text('إضافة موظف'),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          const EmployeeFilters(),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: BlocBuilder<EmployeesCubit, EmployeesState>(
              builder: (context, state) => _EmployeesBody(
                state: state,
                onOpen: (id) => _openDetails(context, id),
                onEdit: (id) => _openEdit(context, id),
                onToggleActive: (employee, isActive) =>
                    _toggleActive(context, employee, isActive: isActive),
                onAdd: () => _openCreate(context),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _EmployeesBody extends StatelessWidget {
  const _EmployeesBody({
    required this.state,
    required this.onOpen,
    required this.onEdit,
    required this.onToggleActive,
    required this.onAdd,
  });

  final EmployeesState state;
  final ValueChanged<String> onOpen;
  final ValueChanged<String> onEdit;
  final void Function(Employee employee, bool isActive) onToggleActive;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<EmployeesCubit>();
    final failure = state.failure;

    if (state.status == ViewStatus.failure && failure != null) {
      return ErrorView(failure: failure, onRetry: cubit.load);
    }
    if (state.employees.isEmpty) {
      if (state.status == ViewStatus.initial ||
          state.status == ViewStatus.loading) {
        return const LoadingView();
      }
      return state.query.hasFilters
          ? IllustratedEmptyView(
              illustration: AppIllustration.emptySearch,
              action: OutlinedButton(
                onPressed: cubit.clearFilters,
                child: const Text('مسح عوامل التصفية'),
              ),
            )
          : IllustratedEmptyView(
              illustration: AppIllustration.emptyEmployees,
              action: FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('إضافة موظف'),
              ),
            );
    }

    return Column(
      children: [
        if (state.status == ViewStatus.loading)
          const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => cubit.load(silent: true),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: EmployeesTable(
                employees: state.employees,
                updatingIds: state.updatingIds,
                onOpen: (employee) => onOpen(employee.id),
                onEdit: (employee) => onEdit(employee.id),
                onToggleActive: onToggleActive,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
