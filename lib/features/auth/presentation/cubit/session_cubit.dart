import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hr_management/core/error/failures.dart';
import 'package:hr_management/core/usecase/usecase.dart';
import 'package:hr_management/features/auth/domain/entities/account_access.dart';
import 'package:hr_management/features/auth/domain/entities/auth_session.dart';
import 'package:hr_management/features/auth/domain/entities/auth_state_change.dart';
import 'package:hr_management/features/auth/domain/usecases/auth_usecases.dart';

enum SessionStatus { unknown, authenticated, unauthenticated }

class SessionState extends Equatable {
  const SessionState({
    this.status = SessionStatus.unknown,
    this.session,
    this.signOutFailure,
    this.isPasswordRecovery = false,
    this.access,
    this.accessFailure,
  });

  final SessionStatus status;
  final AuthSession? session;

  /// Set when the last sign-out attempt failed; the user stays signed in.
  final Failure? signOutFailure;
  final bool isPasswordRecovery;

  /// Which area the signed-in user belongs to. `null` while it is still being
  /// resolved (the router keeps showing the splash screen until then).
  final AccessKind? access;

  /// Set when [access] could not be resolved (e.g. no connection).
  final Failure? accessFailure;

  /// Same user, new flags: keeps everything that is still valid.
  SessionState copyWith({
    Failure? signOutFailure,
    bool clearSignOutFailure = false,
    bool? isPasswordRecovery,
    AccessKind? access,
    bool clearAccess = false,
    Failure? accessFailure,
    bool clearAccessFailure = false,
  }) => SessionState(
    status: status,
    session: session,
    signOutFailure: clearSignOutFailure
        ? null
        : (signOutFailure ?? this.signOutFailure),
    isPasswordRecovery: isPasswordRecovery ?? this.isPasswordRecovery,
    access: clearAccess ? null : (access ?? this.access),
    accessFailure: clearAccessFailure
        ? null
        : (accessFailure ?? this.accessFailure),
  );

  @override
  List<Object?> get props => [
    status,
    session,
    signOutFailure,
    isPasswordRecovery,
    access,
    accessFailure,
  ];
}

/// App-wide session holder. The router listens to it for redirects.
///
/// Session restoration and token refresh are handled by the Supabase data
/// source; this cubit reacts to its state changes and operation results, and
/// resolves which area (management / employee portal / activation) the
/// signed-in user belongs to.
class SessionCubit extends Cubit<SessionState> {
  SessionCubit({
    required RestoreSession restoreSession,
    required SignOut signOut,
    required ObserveAuthState observeAuthState,
    required GetMyAccess getMyAccess,
  }) : _restoreSession = restoreSession,
       _signOut = signOut,
       _observeAuthState = observeAuthState,
       _getMyAccess = getMyAccess,
       super(const SessionState());

  final RestoreSession _restoreSession;
  final SignOut _signOut;
  final ObserveAuthState _observeAuthState;
  final GetMyAccess _getMyAccess;

  StreamSubscription<AuthStateChange>? _subscription;
  bool _resolving = false;

  /// Call once at app start.
  Future<void> start() async {
    await _subscription?.cancel();
    _subscription = _observeAuthState().listen(_onAuthChanged);

    final result = await _restoreSession(const NoParams());
    result.fold(
      // Restoration is unavailable or failed: treat as signed out, unless the
      // auth stream already told us otherwise.
      (_) => _markUnauthenticatedIfUnknown(),
      (session) {
        if (session == null) {
          _markUnauthenticatedIfUnknown();
        } else {
          setSession(session);
        }
      },
    );
  }

  /// Called by the login flow (and by the auth stream) after a sign in.
  void setSession(AuthSession session) => _authenticate(session);

  /// A token refresh re-emits the same user: keep the resolved access so the
  /// screen does not flash back to the splash. A different user (or a first
  /// sign in) resolves access from scratch.
  void _authenticate(AuthSession session, {bool isPasswordRecovery = false}) {
    final sameUser =
        state.status == SessionStatus.authenticated &&
        state.session?.userId == session.userId;
    emit(
      SessionState(
        status: SessionStatus.authenticated,
        session: session,
        isPasswordRecovery: isPasswordRecovery || state.isPasswordRecovery,
        access: sameUser ? state.access : null,
        accessFailure: sameUser ? state.accessFailure : null,
      ),
    );
    final needsResolve =
        !sameUser ||
        (state.access == null && state.accessFailure == null && !_resolving);
    if (needsResolve) unawaited(_resolveAccess(session.userId));
  }

  Future<AccessKind?> _resolveAccess(String userId) async {
    _resolving = true;
    final result = await _getMyAccess(const NoParams());
    _resolving = false;
    // Signed out / switched user while waiting: drop the answer.
    if (isClosed || state.session?.userId != userId) return null;
    return result.fold(
      (failure) {
        emit(state.copyWith(accessFailure: failure));
        return null;
      },
      (kind) {
        emit(state.copyWith(access: kind, clearAccessFailure: true));
        return kind;
      },
    );
  }

  /// Retry after [SessionState.accessFailure] (splash "try again" button).
  Future<void> retryAccess() async {
    final userId = state.session?.userId;
    if (userId == null) return;
    emit(state.copyWith(clearAccessFailure: true, clearAccess: true));
    await _resolveAccess(userId);
  }

  /// Re-reads the access after the account was linked to an employee, so the
  /// router can move the user to the portal. Returns the new access.
  Future<AccessKind?> refreshAccess() async {
    final userId = state.session?.userId;
    if (userId == null) return null;
    return _resolveAccess(userId);
  }

  void clearPasswordRecovery() {
    emit(state.copyWith(isPasswordRecovery: false));
  }

  Future<void> signOut() async {
    // Clear any previous failure first so a repeated failure re-notifies.
    emit(state.copyWith(clearSignOutFailure: true));
    final result = await _signOut(const NoParams());
    result.fold(
      (failure) => emit(state.copyWith(signOutFailure: failure)),
      (_) => emit(const SessionState(status: SessionStatus.unauthenticated)),
    );
  }

  void _onAuthChanged(AuthStateChange change) {
    final session = change.session;
    if (session == null) {
      emit(const SessionState(status: SessionStatus.unauthenticated));
    } else {
      _authenticate(session, isPasswordRecovery: change.isPasswordRecovery);
    }
  }

  void _markUnauthenticatedIfUnknown() {
    if (state.status == SessionStatus.unknown) {
      emit(const SessionState(status: SessionStatus.unauthenticated));
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
