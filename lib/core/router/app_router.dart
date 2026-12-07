import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:hr_management/core/di/injection_container.dart';
import 'package:hr_management/core/router/app_routes.dart';
import 'package:hr_management/core/router/router_refresh.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/core/widgets/app_shell.dart';
import 'package:hr_management/features/attendance/presentation/cubit/attendance_list_cubit.dart';
import 'package:hr_management/features/attendance/presentation/pages/attendance_page.dart';
import 'package:hr_management/features/auth/domain/entities/account_access.dart';
import 'package:hr_management/features/auth/presentation/cubit/activation_cubit.dart';
import 'package:hr_management/features/auth/presentation/cubit/login_cubit.dart';
import 'package:hr_management/features/auth/presentation/cubit/sign_up_cubit.dart';
import 'package:hr_management/features/auth/presentation/pages/account_inactive_page.dart';
import 'package:hr_management/features/auth/presentation/pages/activation_page.dart';
import 'package:hr_management/features/auth/presentation/pages/sign_up_page.dart';
import 'package:hr_management/features/employee_portal/presentation/cubit/portal_cubit.dart';
import 'package:hr_management/features/employee_portal/presentation/pages/employee_portal_page.dart';
import 'package:hr_management/features/auth/presentation/cubit/password_cubits.dart';
import 'package:hr_management/features/auth/presentation/cubit/session_cubit.dart';
import 'package:hr_management/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:hr_management/features/auth/presentation/pages/login_page.dart';
import 'package:hr_management/features/auth/presentation/pages/reset_password_page.dart';
import 'package:hr_management/features/auth/presentation/pages/splash_page.dart';
import 'package:hr_management/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:hr_management/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:hr_management/features/employees/presentation/cubit/employee_details_cubit.dart';
import 'package:hr_management/features/employees/presentation/cubit/employee_form_cubit.dart';
import 'package:hr_management/features/employees/presentation/cubit/employees_cubit.dart';
import 'package:hr_management/features/employees/presentation/pages/employee_details_page.dart';
import 'package:hr_management/features/employees/presentation/pages/employee_form_page.dart';
import 'package:hr_management/features/employees/presentation/pages/employees_page.dart';
import 'package:hr_management/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:hr_management/features/profile/presentation/pages/profile_page.dart';
import 'package:hr_management/features/payroll/presentation/cubit/payroll_report_cubit.dart';
import 'package:hr_management/features/payroll/presentation/pages/payroll_page.dart';

//? it tells the router where to go based on the session state and the current location
//* Resolves the redirect for the current session state and location.
///
/// A signed-in user is kept inside the area they belong to:
/// staff -> management screens, employees -> the portal, accounts that are
/// not linked yet -> activation. The database (RLS) enforces the same limits;
/// this only keeps people from landing on screens that cannot work for them.
String? resolveRedirect({
  required SessionStatus status,
  required String location,
  bool isPasswordRecovery = false,
  AccessKind? access,
}) {
  if (isPasswordRecovery && location != AppRoutes.resetPassword) {
    return AppRoutes.resetPassword;
  }

  switch (status) {
    case SessionStatus.unknown:
      return location == AppRoutes.splash ? null : AppRoutes.splash;
    case SessionStatus.unauthenticated:
      final open =
          AppRoutes.publicRoutes.contains(location) ||
          location == AppRoutes.resetPassword;
      return open ? null : AppRoutes.login;
    case SessionStatus.authenticated:
      if (location == AppRoutes.resetPassword) return null;
      // Access still being resolved (or failed: the splash offers a retry).
      if (access == null) {
        return location == AppRoutes.splash ? null : AppRoutes.splash;
      }
      final home = homeFor(access);
      final authOnly =
          location == AppRoutes.splash ||
          AppRoutes.publicRoutes.contains(location);
      if (authOnly) return home;
      final inPortal =
          location == AppRoutes.portal ||
          location.startsWith('${AppRoutes.portal}/');
      switch (access) {
        case AccessKind.staff:
          final foreign =
              inPortal ||
              location == AppRoutes.activate ||
              location == AppRoutes.accountInactive;
          return foreign ? home : null;
        case AccessKind.employee:
          return inPortal ? null : home;
        case AccessKind.needsActivation:
          return location == AppRoutes.activate ? null : home;
        case AccessKind.employeeInactive:
          return location == AppRoutes.accountInactive ? null : home;
      }
  }
}

/// Landing screen of each area.
String homeFor(AccessKind access) => switch (access) {
  AccessKind.staff => AppRoutes.dashboard,
  AccessKind.employee => AppRoutes.portal,
  AccessKind.needsActivation => AppRoutes.activate,
  AccessKind.employeeInactive => AppRoutes.accountInactive,
};
//? any change in the session state this function will referesh the navigation automatically
//? and check if the user is allowed to go to the current location or not

GoRouter createRouter(SessionCubit session) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: StreamRefreshListenable(session.stream),
    redirect: (context, state) => resolveRedirect(
      status: session.state.status,
      location: state.uri.path,
      isPasswordRecovery: session.state.isPasswordRecovery,
      access: session.state.access,
    ),
    errorBuilder: (context, state) => Scaffold(
      body: EmptyView(
        icon: Icons.travel_explore_outlined,
        title: 'Page not found',
        message: 'The page you opened does not exist.',
        action: FilledButton(
          onPressed: () {
            final access = session.state.access;
            context.go(access == null ? AppRoutes.splash : homeFor(access));
          },
          child: const Text('Back to home'),
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => BlocProvider(
          create: (_) => sl<LoginCubit>(),
          child: const LoginPage(),
        ),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        builder: (context, state) => BlocProvider(
          create: (_) => sl<SignUpCubit>(),
          child: const SignUpPage(),
        ),
      ),
      GoRoute(
        path: AppRoutes.activate,
        builder: (context, state) => BlocProvider(
          create: (_) => sl<ActivationCubit>(),
          child: const ActivationPage(),
        ),
      ),
      GoRoute(
        path: AppRoutes.accountInactive,
        builder: (context, state) => const AccountInactivePage(),
      ),
      GoRoute(
        path: AppRoutes.portal,
        builder: (context, state) => BlocProvider(
          create: (_) => sl<PortalCubit>()..init(),
          child: const EmployeePortalPage(),
        ),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => BlocProvider(
          create: (_) => sl<ForgotPasswordCubit>(),
          child: const ForgotPasswordPage(),
        ),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) => BlocProvider(
          create: (_) => sl<ResetPasswordCubit>(),
          child: const ResetPasswordPage(),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: AppRoutes.dashboard,
            builder: (context, state) => MultiBlocProvider(
              providers: [
                BlocProvider(create: (_) => sl<DashboardCubit>()..load()),
                // Supplies the user's name for the welcome banner.
                BlocProvider(create: (_) => sl<ProfileCubit>()..load()),
              ],
              child: const DashboardPage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.employees,
            builder: (context, state) => BlocProvider(
              create: (_) => sl<EmployeesCubit>()..init(),
              child: const EmployeesPage(),
            ),
          ),
          // Must come before `/employees/:id`, or "new" is read as an id.
          GoRoute(
            path: AppRoutes.employeeNew,
            builder: (context, state) => BlocProvider(
              create: (_) => sl<EmployeeFormCubit>()..init(),
              child: const EmployeeFormPage(),
            ),
          ),
          GoRoute(
            path: '/employees/:id',
            builder: (context, state) {
              final id = state.pathParameters['id']!;
              return BlocProvider(
                create: (_) => sl<EmployeeDetailsCubit>()..load(id),
                child: EmployeeDetailsPage(employeeId: id),
              );
            },
          ),
          GoRoute(
            path: '/employees/:id/edit',
            builder: (context, state) {
              final id = state.pathParameters['id']!;
              return BlocProvider(
                create: (_) => sl<EmployeeFormCubit>()..init(employeeId: id),
                child: EmployeeFormPage(employeeId: id),
              );
            },
          ),
          GoRoute(
            path: AppRoutes.attendance,
            builder: (context, state) => BlocProvider(
              create: (_) => sl<AttendanceListCubit>()..init(),
              child: const AttendancePage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.payroll,
            builder: (context, state) => BlocProvider(
              create: (_) => sl<PayrollReportCubit>()..load(),
              child: const PayrollPage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.profile,
            builder: (context, state) => BlocProvider(
              create: (_) => sl<ProfileCubit>()..load(),
              child: const ProfilePage(),
            ),
          ),
        ],
      ),
    ],
  );
}
