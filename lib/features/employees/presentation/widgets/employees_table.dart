import 'package:flutter/material.dart';
import 'package:hr_management/core/theme/app_colors.dart';
import 'package:hr_management/core/utils/formatters.dart';
import 'package:hr_management/core/widgets/app_table.dart';
import 'package:hr_management/core/widgets/avatar_initials.dart';
import 'package:hr_management/core/widgets/menu_item_label.dart';
import 'package:hr_management/features/employees/domain/entities/employee.dart';

/// Employees as a table. Each row has an active/inactive switch and an edit
/// button; tapping the row itself still opens the employee details.
class EmployeesTable extends StatelessWidget {
  const EmployeesTable({
    required this.employees,
    required this.onOpen,
    required this.onEdit,
    required this.onToggleActive,
    super.key,
    this.updatingIds = const {},
  });

  final List<Employee> employees;
  final ValueChanged<Employee> onOpen;
  final ValueChanged<Employee> onEdit;

  /// Called with the employee and the status the user asked for.
  final void Function(Employee employee, bool isActive) onToggleActive;

  /// Employees whose status change is in flight (their switch is replaced by
  /// a spinner and cannot be pressed again).
  final Set<String> updatingIds;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final muted = textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);

    return LayoutBuilder(
      builder: (context, constraints) {
        // Phones: only the key columns, no horizontal scrolling.
        if (constraints.maxWidth < 640) {
          return AppTable(
            minWidth: 0,
            onRowTap: (i) => onOpen(employees[i]),
            columns: const [
              AppTableColumn('الموظف', flex: 5),
              AppTableColumn('الحالة', width: 92),
              AppTableColumn('', width: 48),
            ],
            rows: [
              for (final e in employees)
                [
                  Row(
                    children: [
                      AvatarInitials(
                        name: e.fullName,
                        size: 34,
                        imageUrl: e.photoUrl,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          e.fullName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  _StatusBadge(active: e.isActive),
                  _MobileRowMenu(
                    employee: e,
                    busy: updatingIds.contains(e.id),
                    onEdit: onEdit,
                    onToggleActive: onToggleActive,
                  ),
                ],
            ],
          );
        }
        return _fullTable(muted, textTheme, scheme);
      },
    );
  }

  Widget _fullTable(
    TextStyle? muted,
    TextTheme textTheme,
    ColorScheme scheme,
  ) {
    return AppTable(
      minWidth: 860,
      onRowTap: (i) => onOpen(employees[i]),
      columns: const [
        AppTableColumn('الموظف', flex: 4),
        AppTableColumn('القسم', flex: 3),
        AppTableColumn('الهاتف', flex: 3),
        AppTableColumn('الدوام', flex: 3),
        AppTableColumn('الحالة', width: 130),
        AppTableColumn('', width: 84),
      ],
      rows: [
        for (final e in employees)
          [
            Row(
              children: [
                AvatarInitials(
                        name: e.fullName,
                        size: 34,
                        imageUrl: e.photoUrl,
                      ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    e.fullName,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Text(e.departmentName ?? 'بدون قسم', style: muted),
            Text(e.phone, style: muted, textDirection: TextDirection.ltr),
            Text(
              '${AppFormat.time(e.checkInTime)} - ${AppFormat.time(e.checkOutTime)}',
              style: muted,
              textDirection: TextDirection.ltr,
            ),
            _StatusToggle(
              employee: e,
              busy: updatingIds.contains(e.id),
              onChanged: onToggleActive,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _EditButton(employee: e, onEdit: onEdit),
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
          ],
      ],
    );
  }
}

/// Status pill: a coloured dot and the current state ("نشط" / "غير نشط").
/// Tapping it flips the state, and the pill says so with a power icon and a
/// tooltip. It only changes after the backend confirms (the list is replaced
/// by the cubit) and shows a spinner meanwhile, at the same size, so the row
/// does not jump and it cannot be submitted twice.
///
/// Deactivating asks for confirmation in the page; activating does not.
class _StatusToggle extends StatelessWidget {
  const _StatusToggle({
    required this.employee,
    required this.busy,
    required this.onChanged,
    this.compact = false,
  });

  final Employee employee;
  final bool busy;
  final void Function(Employee employee, bool isActive) onChanged;

  /// Phones: no power icon, to save width.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final active = employee.isActive;
    final fg = active ? AppColors.success : AppColors.neutral;
    final bg = active ? AppColors.successBg : AppColors.neutralBg;
    final label = active ? 'نشط' : 'غير نشط';

    final leading = busy
        ? SizedBox(
            width: 10,
            height: 10,
            child: CircularProgressIndicator(strokeWidth: 1.8, color: fg),
          )
        : Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          );

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Tooltip(
        message: active ? 'إيقاف الموظف' : 'تفعيل الموظف',
        child: Semantics(
          button: true,
          label: active
              ? 'إيقاف ${employee.fullName}'
              : 'تفعيل ${employee.fullName}',
          child: Material(
            color: bg,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: busy ? null : () => onChanged(employee, !active),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 7, 10, 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    leading,
                    const SizedBox(width: 7),
                    Text(
                      label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (!compact) ...[
                      const SizedBox(width: 6),
                      Icon(
                        Icons.power_settings_new_rounded,
                        size: 14,
                        color: fg.withValues(alpha: 0.75),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Read-only status pill for phones. Changing the status happens from the
/// row's menu ([_MobileRowMenu]), not by tapping the pill.
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final fg = active ? AppColors.success : AppColors.neutral;
    final bg = active ? AppColors.successBg : AppColors.neutralBg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: bg, shape: BoxShape.rectangle,
          borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            active ? 'نشط' : 'غير نشط',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Three-dot menu on phone rows: edit, and deactivate / activate. Uses the
/// same callbacks as the desktop buttons, so the page still asks for
/// confirmation before deactivating. While the status change is in flight the
/// menu is replaced by a spinner of the same size.
class _MobileRowMenu extends StatelessWidget {
  const _MobileRowMenu({
    required this.employee,
    required this.busy,
    required this.onEdit,
    required this.onToggleActive,
  });

  final Employee employee;
  final bool busy;
  final ValueChanged<Employee> onEdit;
  final void Function(Employee employee, bool isActive) onToggleActive;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    final active = employee.isActive;
    return PopupMenuButton<String>(
      tooltip: 'المزيد',
      icon: const Icon(Icons.more_vert),
      onSelected: (value) {
        if (value == 'edit') {
          onEdit(employee);
        } else if (value == 'toggle') {
          onToggleActive(employee, !active);
        }
      },
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        const PopupMenuItem<String>(
          value: 'edit',
          child: MenuItemLabel(icon: Icons.edit_outlined, label: 'تعديل'),
        ),
        PopupMenuItem<String>(
          value: 'toggle',
          child: active
              ? const MenuItemLabel(
                  icon: Icons.person_off_outlined,
                  label: 'إيقاف الموظف',
                  color: AppColors.danger,
                )
              : const MenuItemLabel(
                  icon: Icons.person_outline,
                  label: 'تفعيل الموظف',
                  color: AppColors.success,
                ),
        ),
      ],
    );
  }
}

class _EditButton extends StatelessWidget {
  const _EditButton({required this.employee, required this.onEdit});

  final Employee employee;
  final ValueChanged<Employee> onEdit;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'تعديل',
      visualDensity: VisualDensity.compact,
      onPressed: () => onEdit(employee),
      icon: const Icon(Icons.edit_outlined, size: 20),
    );
  }
}
