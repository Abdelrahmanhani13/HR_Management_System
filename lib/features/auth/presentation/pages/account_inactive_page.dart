import 'package:flutter/material.dart';
import 'package:hr_management/core/widgets/state_views.dart';
import 'package:hr_management/features/auth/presentation/widgets/sign_out_action.dart';

/// The account is linked to an employee record that is not active.
class AccountInactivePage extends StatelessWidget {
  const AccountInactivePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: EmptyView(
        icon: Icons.person_off_outlined,
        title: 'الحساب غير نشط',
        message:
            'سجل الموظف المرتبط بهذا الحساب غير نشط حاليًا. '
            'تواصل مع الموارد البشرية لإعادة تفعيله.',
        action: FilledButton(
          onPressed: () => confirmAndSignOut(context),
          child: const Text('تسجيل الخروج'),
        ),
      ),
    );
  }
}
