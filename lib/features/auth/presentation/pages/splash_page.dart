import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/features/auth/presentation/cubit/session_cubit.dart';

/// Shown while the session / the user's access is being resolved. If the
/// access cannot be loaded (e.g. no connection) it offers a retry and a way
/// out, so the user is never stuck on a spinner.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocBuilder<SessionCubit, SessionState>(
        buildWhen: (p, c) => p.accessFailure != c.accessFailure,
        builder: (context, state) {
          final failure = state.accessFailure;
          if (failure == null) return const LoadingView();
          final cubit = context.read<SessionCubit>();
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ErrorView(failure: failure, onRetry: cubit.retryAccess),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: cubit.signOut,
                child: const Text('تسجيل الخروج'),
              ),
            ],
          );
        },
      ),
    );
  }
}
