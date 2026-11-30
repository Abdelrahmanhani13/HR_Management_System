import 'package:flutter/foundation.dart';

/// Development-only login shortcut.
///
/// The values are compiled in with `--dart-define`, so they do not depend on
/// the browser origin (a different `flutter run -d web-server` port means a
/// different localStorage, which is why saved credentials get lost there).
/// They are never present in a release build, which is not given the defines,
/// and the button is also hidden unless [kDebugMode] is true.
///
/// ```
/// flutter run -d web-server --web-port=5000 \
///   --dart-define=DEV_EMAIL=admin@company.com \
///   --dart-define=DEV_PASSWORD=your-password
/// ```
abstract final class DevCredentials {
  static const String email = String.fromEnvironment('DEV_EMAIL');
  static const String password = String.fromEnvironment('DEV_PASSWORD');

  static bool get available =>
      kDebugMode && email.isNotEmpty && password.isNotEmpty;
}
