import 'package:shared_preferences/shared_preferences.dart';

/// "تذكرني": هل نُبقي الجلسة بعد إعادة فتح التطبيق + آخر بريد مستخدم.
///
/// كلمة المرور لا تُخزَّن أبدًا. الجلسة نفسها يحفظها Supabase.
abstract final class RememberMe {
  static const String _enabledKey = 'remember_me';
  static const String _emailKey = 'remember_me_email';

  /// الافتراضي `true` (نفس السلوك القديم: الجلسة تبقى).
  static Future<({bool enabled, String email})> load() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      enabled: prefs.getBool(_enabledKey) ?? true,
      email: prefs.getString(_emailKey) ?? '',
    );
  }

  static Future<void> save({
    required bool enabled,
    required String email,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
    if (enabled) {
      await prefs.setString(_emailKey, email.trim());
    } else {
      await prefs.remove(_emailKey);
    }
  }
}
