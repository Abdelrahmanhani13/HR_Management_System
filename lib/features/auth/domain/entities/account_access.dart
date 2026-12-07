/// Where a signed-in user belongs in the app.
enum AccessKind {
  /// Has a role other than "Employee": the management area.
  staff,

  /// Linked, active employee with the "Employee" role: the self-service portal.
  employee,

  /// Signed in (email confirmed) but not linked to an employee record yet.
  needsActivation,

  /// Linked to an employee record that is not active (or no longer visible).
  employeeInactive,
}

/// Result of `claim_my_employee` (the codes the SQL function returns).
enum ClaimOutcome {
  linked,
  alreadyLinked,
  noMatch,
  tooManyAttempts,
  emailNotConfirmed,
  roleMissing,
  unknown,
}

/// Decides [AccessKind] from the user's role and whether an active employee
/// record is linked to the account. Pure, so it is easy to test.
abstract final class AccessResolver {
  /// Name of the role `claim_my_employee` assigns (`roles.name`).
  static const String employeeRoleName = 'Employee';

  static AccessKind resolve({
    required String? roleName,
    required bool hasActiveEmployee,
  }) {
    final role = roleName?.trim() ?? '';
    final hasRole = role.isNotEmpty;
    final isEmployeeRole =
        hasRole && role.toLowerCase() == employeeRoleName.toLowerCase();

    if (hasRole && !isEmployeeRole) return AccessKind.staff;
    if (hasActiveEmployee) return AccessKind.employee;
    return isEmployeeRole
        ? AccessKind.employeeInactive
        : AccessKind.needsActivation;
  }
}
