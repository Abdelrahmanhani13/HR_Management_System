import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/core/widgets/form_fields.dart';
import 'package:hr_management/core/widgets/inline_banner.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/auth/presentation/cubit/activation_cubit.dart';
import 'package:hr_management/features/auth/presentation/cubit/session_cubit.dart';
import 'package:hr_management/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:hr_management/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:hr_management/features/auth/presentation/widgets/submit_button.dart';
import 'package:hr_management/features/employees/domain/employee_rules.dart';
import 'package:hr_management/features/employees/presentation/utils/employee_validators.dart';

/// Second step of employee sign-up: the account is linked to its employee
/// record only when national id, date of birth and phone all match.
class ActivationPage extends StatefulWidget {
  const ActivationPage({super.key});

  @override
  State<ActivationPage> createState() => _ActivationPageState();
}

class _ActivationPageState extends State<ActivationPage> {
  final _formKey = GlobalKey<FormState>();
  final _nationalId = TextEditingController();
  final _phone = TextEditingController();
  DateTime? _birthDate;

  @override
  void dispose() {
    _nationalId.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<ActivationCubit>().submit(
      nationalId: EmployeeRules.normalizeNationalId(_nationalId.text),
      birthDate: _birthDate!,
      phone: EmployeeRules.normalizePhone(_phone.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final email = context.select<SessionCubit, String?>(
      (c) => c.state.session?.email,
    );
    return BlocBuilder<ActivationCubit, ActivationState>(
      builder: (context, state) {
        final busy = state.status == SubmissionStatus.submitting;
        return AuthScaffold(
          title: 'تفعيل حساب الموظف',
          subtitle: 'أدخل بياناتك كما هي مسجلة لدى الشركة لربط حسابك بسجلك.',
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (email != null && email.isNotEmpty) ...[
                  Text(
                    'الحساب: $email',
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (state.message != null) ...[
                  InlineBanner(
                    message: state.message!,
                    tone: StatusTone.danger,
                    icon: Icons.error_outline,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                TextFormField(
                  controller: _nationalId,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [LengthLimitingTextInputFormatter(14)],
                  decoration: const InputDecoration(
                    labelText: 'الرقم القومي',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  validator: EmployeeValidators.nationalId,
                ),
                const SizedBox(height: AppSpacing.md),
                AppDateField(
                  label: 'تاريخ الميلاد',
                  firstDate: DateTime(1940),
                  lastDate: DateTime.now(),
                  onChanged: (d) => _birthDate = d,
                  validator: (d) => d == null ? 'اختر تاريخ الميلاد' : null,
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _phone,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: 'رقم الهاتف',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: EmployeeValidators.phone,
                ),
                const SizedBox(height: AppSpacing.md),
                SubmitButton(label: 'تفعيل الحساب', busy: busy, onPressed: _submit),
                TextButton(
                  onPressed: busy ? null : () => confirmAndSignOut(context),
                  child: const Text('تسجيل الخروج'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
