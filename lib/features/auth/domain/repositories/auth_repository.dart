import 'package:fpdart/fpdart.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/features/auth/domain/entities/account_access.dart';
import 'package:hr_management/features/auth/domain/entities/auth_session.dart';
import 'package:hr_management/features/auth/domain/entities/auth_state_change.dart';

abstract class AuthRepository {
  /// Emits whenever the session changes (sign in, sign out, refresh, recovery).
  Stream<AuthStateChange> authStateChanges();

  /// Restores a persisted session on app start. `Right(null)` means "none".
  Future<Either<Failure, AuthSession?>> restoreSession();

  Future<Either<Failure, AuthSession>> signIn({
    required String email,
    required String password,
  });

  //? unit like void -> return nothing
  Future<Either<Failure, Unit>> signOut();

  Future<Either<Failure, Unit>> sendPasswordResetEmail(String email);

  /// Sets a new password for the user in the current (recovery) session.
  Future<Either<Failure, Unit>> updatePassword(String newPassword);

  /// Creates an account. With email confirmation on, no session is started
  /// until the user opens the link in the email.
  Future<Either<Failure, Unit>> signUp({
    required String email,
    required String password,
  });

  Future<Either<Failure, Unit>> resendConfirmationEmail(String email);

  /// Which area of the app the signed-in user belongs to.
  Future<Either<Failure, AccessKind>> getMyAccess();

  /// Links the account to an employee record after an identity check.
  Future<Either<Failure, ClaimOutcome>> claimEmployee({
    required String nationalId,
    required DateTime birthDate,
    required String phone,
  });
}
