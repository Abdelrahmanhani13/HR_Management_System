import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/core/utils/view_status.dart';
import 'package:hr_management/features/auth/domain/usecases/auth_usecases.dart';

class SignUpState extends Equatable {
  const SignUpState({
    this.status = SubmissionStatus.idle,
    this.email,
    this.failure,
    this.resendStatus = SubmissionStatus.idle,
    this.resendFailure,
  });

  final SubmissionStatus status;

  /// The address the confirmation link was sent to (set on success).
  final String? email;
  final Failure? failure;
  final SubmissionStatus resendStatus;
  final Failure? resendFailure;

  @override
  List<Object?> get props =>
      [status, email, failure, resendStatus, resendFailure];
}

class SignUpCubit extends Cubit<SignUpState> {
  SignUpCubit(this._signUp, this._resend) : super(const SignUpState());

  final SignUp _signUp;
  final ResendConfirmationEmail _resend;

  Future<void> submit({required String email, required String password}) async {
    if (state.status == SubmissionStatus.submitting) return;
    emit(const SignUpState(status: SubmissionStatus.submitting));
    final result = await _signUp(SignInParams(email: email, password: password));
    if (isClosed) return;
    result.fold(
      (failure) => emit(
        SignUpState(status: SubmissionStatus.failure, failure: failure),
      ),
      // With "Confirm email" on, the user must open the link before signing in.
      // With it off, a session starts and the router leaves this screen.
      (_) => emit(
        SignUpState(status: SubmissionStatus.success, email: email.trim()),
      ),
    );
  }

  Future<void> resend() async {
    final email = state.email;
    if (email == null || state.resendStatus == SubmissionStatus.submitting) {
      return;
    }
    emit(
      SignUpState(
        status: state.status,
        email: email,
        resendStatus: SubmissionStatus.submitting,
      ),
    );
    final result = await _resend(email);
    if (isClosed) return;
    result.fold(
      (failure) => emit(
        SignUpState(
          status: state.status,
          email: email,
          resendStatus: SubmissionStatus.failure,
          resendFailure: failure,
        ),
      ),
      (_) => emit(
        SignUpState(
          status: state.status,
          email: email,
          resendStatus: SubmissionStatus.success,
        ),
      ),
    );
  }

  /// Back to the form (e.g. to fix a mistyped email).
  void edit() => emit(const SignUpState());
}
