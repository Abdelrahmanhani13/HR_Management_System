import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:hr_management/app.dart';
import 'package:hr_management/core/config/remember_me.dart';
import 'package:hr_management/core/di/injection_container.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'ar';

  // تحميل ملف .env
  await dotenv.load(fileName: '.env');

  // Initialize Supabase
  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    publishableKey: dotenv.env['SUPABASE_PUBLISHABLE_KEY']!,
  );

  // "تذكرني" غير مفعّلة: امسح الجلسة المحفوظة محليًا عند فتح التطبيق.
  final remember = await RememberMe.load();
  if (!remember.enabled) {
    try {
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // لا شيء: سيظهر تسجيل الدخول إن لم توجد جلسة.
    }
  }

  configureDependencies();
  runApp(const HrApp());
}
