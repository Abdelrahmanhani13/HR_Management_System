//? Dealing with Data Layer

//* we can use appexception as a type of exception
//* example: throw AppException('Something went wrong'); and on AppException {}

class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';

  //* runtime is different types of exceptions
  //* message is the message that we pass when we throw the exception
}

class NotImplementedAppException extends AppException {
  const NotImplementedAppException(this.operation)
    : super('Not implemented yet: $operation');

  /// Dotted name of the pending operation, e.g. `employees.getEmployees`.
  final String operation;
}

class AuthAppException extends AppException {
  const AuthAppException(super.message);
}

//* user has not specific permission or problem in rls policy
class PermissionAppException extends AppException {
  const PermissionAppException(super.message);
}

class NotFoundAppException extends AppException {
  const NotFoundAppException(super.message);
}

/// Unique / check-constraint violations (e.g. duplicate phone or national id).
class ConflictAppException extends AppException {
  const ConflictAppException(super.message, {this.field});

  /// Column the problem belongs to (e.g. `phone`), so the form can show the
  /// message under that text field instead of in a dialog.
  final String? field;
}

class NetworkAppException extends AppException {
  const NetworkAppException(super.message);
}

class ServerAppException extends AppException {
  const ServerAppException(super.message);
}
