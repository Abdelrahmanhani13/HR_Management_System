import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:hr_management/core/router/app_routes.dart';
import 'package:hr_management/core/theme/app_colors.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/responsive.dart';
import 'package:hr_management/core/widgets/app_assets.dart';
import 'package:hr_management/core/widgets/feedback.dart';
import 'package:hr_management/features/auth/presentation/cubit/session_cubit.dart';
import 'package:hr_management/features/auth/presentation/widgets/sign_out_action.dart';

class _Destination {
  const _Destination(this.label, this.path, this.icon, this.selectedIcon);

  final String label;
  final String path;
  final IconData icon;
  final IconData selectedIcon;
}

const _destinations = [
  _Destination(
    'الرئيسية',
    AppRoutes.dashboard,
    Icons.space_dashboard_outlined,
    Icons.space_dashboard,
  ),
  _Destination(
    'الموظفون',
    AppRoutes.employees,
    Icons.groups_outlined,
    Icons.groups,
  ),
  _Destination(
    'الحضور',
    AppRoutes.attendance,
    Icons.event_available_outlined,
    Icons.event_available,
  ),
  _Destination(
    'الرواتب',
    AppRoutes.payroll,
    Icons.payments_outlined,
    Icons.payments,
  ),
  _Destination('حسابي', AppRoutes.profile, Icons.person_outline, Icons.person),
];

/// Navigation frame around the signed-in screens: a bottom bar on phones, a
/// rail on tablets and a labelled rail on desktops.
class AppShell extends StatelessWidget {
  const AppShell({required this.location, required this.child, super.key});

  final String location;
  final Widget child;

  int get _selectedIndex {
    final index = _destinations.indexWhere(
      (d) => location == d.path || location.startsWith('${d.path}/'),
    );
    return index < 0 ? 0 : index;
  }

  void _select(BuildContext context, int index) {
    final path = _destinations[index].path;
    if (path != location) context.go(path);
  }

  @override
  Widget build(BuildContext context) {
    final size = Responsive.of(context);
    final index = _selectedIndex;

    return BlocListener<SessionCubit, SessionState>(
      listenWhen: (p, c) =>
          c.signOutFailure != null && p.signOutFailure != c.signOutFailure,
      listener: (context, state) => showAppSnackBar(
        context,
        state.signOutFailure?.message ?? 'تعذر تسجيل الخروج.',
        isError: true,
      ),
      child: Scaffold(
        // SafeArea keeps content clear of the status bar / notch / rounded
        // corners. On phones the bottom bar handles the bottom inset itself.
        body: SafeArea(
          bottom: size != ScreenSize.compact,
          child: size == ScreenSize.compact
              ? child
              : Row(
                  children: [
                    _Sidebar(
                      selectedIndex: index,
                      extended: size == ScreenSize.expanded,
                      onSelect: (i) => _select(context, i),
                    ),
                    Expanded(child: child),
                  ],
                ),
        ),
        bottomNavigationBar: size == ScreenSize.compact
            ? NavigationBar(
                selectedIndex: index,
                onDestinationSelected: (i) => _select(context, i),
                destinations: [
                  for (final d in _destinations)
                    NavigationDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: d.label,
                    ),
                ],
              )
            : null,
      ),
    );
  }
}

/// Sidebar for tablets (icons only, with tooltips) and desktops (labelled).
/// It scrolls when the window is short instead of overflowing.
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selectedIndex,
    required this.extended,
    required this.onSelect,
  });

  final int selectedIndex;
  final bool extended;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: extended ? 264 : 88,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: BorderDirectional(end: BorderSide(color: AppColors.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: extended ? 16 : 12,
                  vertical: AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: _Brand(extended: extended)),
                    const SizedBox(height: AppSpacing.lg + 4),
                    if (extended)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 8,
                          bottom: AppSpacing.sm,
                        ),
                        child: Text(
                          'القائمة الرئيسية',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    for (var i = 0; i < _destinations.length; i++)
                      _NavItem(
                        destination: _destinations[i],
                        selected: i == selectedIndex,
                        extended: extended,
                        onTap: () => onSelect(i),
                      ),
                    const Spacer(),
                    const Divider(),
                    const SizedBox(height: AppSpacing.sm),
                    _NavItem(
                      destination: const _Destination(
                        'تسجيل الخروج',
                        '',
                        Icons.logout,
                        Icons.logout,
                      ),
                      selected: false,
                      extended: extended,
                      danger: true,
                      onTap: () => confirmAndSignOut(context),
                    ),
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

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.extended,
    required this.onTap,
    this.danger = false,
  });

  final _Destination destination;
  final bool selected;
  final bool extended;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.sm);
    final Color foreground = selected
        ? Colors.white
        : (danger ? AppColors.danger : AppColors.textSecondary);

    final item = Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        selected: selected,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: selected ? AppColors.brandGradient : null,
              borderRadius: radius,
              boxShadow: selected ? AppShadows.brand : null,
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              hoverColor: danger
                  ? AppColors.dangerBg
                  : AppColors.hover.withValues(alpha: 0.8),
              child: Container(
                height: 48,
                padding: EdgeInsets.symmetric(horizontal: extended ? 14 : 0),
                child: Row(
                  mainAxisAlignment: extended
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    Icon(
                      selected ? destination.selectedIcon : destination.icon,
                      color: foreground,
                      size: 22,
                    ),
                    if (extended) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          destination.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: foreground,
                            fontSize: 15,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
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

    return extended ? item : Tooltip(message: destination.label, child: item);
  }
}

/// Company mark: the full logo on the extended rail, the emblem on the
/// collapsed one. Aspect ratios are preserved; nothing is stretched.
class _Brand extends StatelessWidget {
  const _Brand({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) {
    if (extended) {
      return Image.asset(
        AppAssets.logo,
        width: 168,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel: 'Pioneers Digital Integration',
      );
    }
    return Image.asset(
      AppAssets.emblem,
      width: 44,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Pioneers',
    );
  }
}
