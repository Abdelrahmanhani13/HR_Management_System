import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/features/auth/domain/entities/account_access.dart';
import 'package:hr_management/features/auth/domain/usecases/auth_usecases.dart';
import 'package:hr_management/features/auth/presentation/cubit/session_cubit.dart';

class ActivationState extends Equatable {
  const ActivationState({
    this.status = SubmissionStatus.idle,
    this.message,
  });

  final SubmissionStatus status;

  /// Arabic message for the last failed attempt.
  final String? message;

  @override
  List<Object?> get props => [status, message];
}

/// Links the signed-in account to its employee record (identity check done by
/// the `claim_my_employee` function), then asks the session to re-resolve
/// access so the router moves the user to the portal.
class ActivationCubit extends Cubit<ActivationState> {
  ActivationCubit({
    required ClaimEmployee claimEmployee,
    required SessionCubit session,
  }) : _claim = claimEmployee,
       _session = session,
       super(const ActivationState());

  final ClaimEmployee _claim;
  final SessionCubit _session;

  /// Same wording for every mismatch: it never says WHICH field was wrong.
  static String messageFor(ClaimOutcome outcome) => switch (outcome) {
    ClaimOutcome.noMatch =>
      'البيانات غير مطابقة لأي موظف نشط. تأكد من الرقم القومي وتاريخ الميلاد '
          'ورقم الهاتف كما هي مسجلة لدى الشركة.',
    ClaimOutcome.tooManyAttempts =>
      'محاولات كثيرة خاطئة. حاول مرة أخرى بعد ساعة، أو تواصل مع المسؤول.',
    ClaimOutcome.emailNotConfirmed =>
      'أكّد بريدك الإلكتروني أولًا من الرسالة التي وصلتك، ثم أعد المحاولة.',
    ClaimOutcome.roleMissing =>
      'حسابات الموظفين غير مُهيّأة بعد. تواصل مع مسؤول النظام.',
    ClaimOutcome.unknown => 'تعذر تفعيل الحساب. حاول مرة أخرى.',
    ClaimOutcome.linked || ClaimOutcome.alreadyLinked => '',
  };

  Future<void> submit({
    required String nationalId,
    required DateTime birthDate,
    required String phone,
  }) async {
    if (state.status == SubmissionStatus.submitting) return;
    emit(const ActivationState(status: SubmissionStatus.submitting));

    final result = await _claim(
      ClaimEmployeeParams(
        nationalId: nationalId,
        birthDate: birthDate,
        phone: phone,
      ),
    );
    if (isClosed) return;

    final outcome = result.fold<ClaimOutcome?>((failure) {
      emit(
        ActivationState(
          status: SubmissionStatus.failure,
          message: failure.message,
        ),
      );
      return null;
    }, (o) => o);
    if (outcome == null) return;

    if (outcome != ClaimOutcome.linked &&
        outcome != ClaimOutcome.alreadyLinked) {
      emit(
        ActivationState(
          status: SubmissionStatus.failure,
          message: messageFor(outcome),
        ),
      );
      return;
    }

    // Linked. The router leaves this screen once access becomes `employee`.
    final access = await _session.refreshAccess();
    if (isClosed) return;
    if (access == AccessKind.needsActivation || access == null) {
      // E.g. the record was linked before but is not active: nothing more the
      // user can do here, so say so instead of looping.
      emit(
        const ActivationState(
          status: SubmissionStatus.failure,
          message:
              'حسابك مرتبط بسجل موظف غير نشط أو لا يمكن عرضه. تواصل مع المسؤول.',
        ),
      );
      return;
    }
    emit(const ActivationState(status: SubmissionStatus.success));
  }
}
