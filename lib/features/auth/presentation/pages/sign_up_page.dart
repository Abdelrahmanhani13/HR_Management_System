import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:hr_management/core/router/app_routes.dart';
import 'package:hr_management/core/theme/app_spacing.dart';
import 'package:hr_management/core/utils/validators.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/core/widgets/inline_banner.dart';
import 'package:hr_management/core/widgets/status_chip.dart';
import 'package:hr_management/features/auth/presentation/cubit/sign_up_cubit.dart';
import 'package:hr_management/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:hr_management/features/auth/presentation/widgets/submit_button.dart';

/// Employee self sign-up. The account does nothing until it is activated with
/// the employee's identity data (see the activation screen).
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<SignUpCubit>().submit(
      email: _email.text,
      password: _password.text,
    );
  }

  void _backToLogin() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.login);

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SignUpCubit, SignUpState>(
      listenWhen: (p, c) =>
          p.status != SubmissionStatus.success &&
          c.status == SubmissionStatus.success,
      listener: (context, state) => TextInput.finishAutofillContext(),
      builder: (context, state) {
        final sent = state.status == SubmissionStatus.success;
        return AuthScaffold(
          title: sent ? 'تحقق من بريدك' : 'إنشاء حساب موظف',
          subtitle: sent
              ? 'أرسلنا رابط التأكيد إلى ${state.email}.'
              : 'أنشئ حسابك أولًا، ثم فعّله ببياناتك الوظيفية.',
          child: sent ? _sent(context, state) : _form(context, state),
        );
      },
    );
  }

  Widget _sent(BuildContext context, SignUpState state) {
    final cubit = context.read<SignUpCubit>();
    final resending = state.resendStatus == SubmissionStatus.submitting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const InlineBanner(
          message:
              'افتح الرابط في الرسالة لتأكيد بريدك، ثم سجّل الدخول وأدخل بياناتك '
              'الوظيفية لتفعيل الحساب. إن لم تجدها، راجع البريد المزعج.',
          tone: StatusTone.info,
          icon: Icons.mark_email_unread_outlined,
        ),
        if (state.resendStatus == SubmissionStatus.success) ...[
          const SizedBox(height: AppSpacing.sm),
          const InlineBanner(
            message: 'تمت إعادة إرسال الرسالة.',
            tone: StatusTone.success,
            icon: Icons.check_circle_outline,
          ),
        ],
        if (state.resendFailure != null) ...[
          const SizedBox(height: AppSpacing.sm),
          InlineBanner.failure(state.resendFailure!),
        ],
        const SizedBox(height: AppSpacing.md),
        OutlinedButton(
          onPressed: resending ? null : cubit.resend,
          child: resending
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('إعادة إرسال الرسالة'),
        ),
        TextButton(onPressed: cubit.edit, child: const Text('تغيير البريد')),
        FilledButton(
          onPressed: _backToLogin,
          child: const Text('الذهاب إلى تسجيل الدخول'),
        ),
      ],
    );
  }

  Widget _form(BuildContext context, SignUpState state) {
    final busy = state.status == SubmissionStatus.submitting;
    final failure = state.failure;
    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (failure != null) ...[
              InlineBanner.failure(failure),
              const SizedBox(height: AppSpacing.md),
            ],
            TextFormField(
              controller: _email,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: Validators.email,
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _password,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              obscureText: _obscure,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: 'كلمة المرور',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: Validators.newPassword,
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _confirm,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'تأكيد كلمة المرور',
                prefixIcon: Icon(Icons.lock_outline),
              ),
              validator: (v) => Validators.confirmPassword(v, _password.text),
            ),
            const SizedBox(height: AppSpacing.md),
            SubmitButton(label: 'إنشاء الحساب', busy: busy, onPressed: _submit),
            TextButton(
              onPressed: busy ? null : _backToLogin,
              child: const Text('لديك حساب؟ سجّل الدخول'),
            ),
          ],
        ),
      ),
    );
  }
}
