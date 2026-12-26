import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'data/admin_auth_service.dart';
import 'firebase_options.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/admin_login_screen.dart';

/// SA Listings — admin app (owner only, never published).
/// Same Firebase project as main_app. Firebase init is guarded so the
/// app shows a setup hint instead of crashing before
/// `flutterfire configure` has been run for admin_app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
  } catch (_) {
    firebaseReady = false;
  }

  // If an admin session already exists, verify it is still an admin
  // before landing on the dashboard; otherwise drop to login/signed-out.
  Widget home;
  if (!firebaseReady) {
    home = const AdminLoginScreen(firebaseReady: false);
  } else {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      var stillAdmin = false;
      try {
        stillAdmin = await AdminAuthService().isAdminUser(user);
      } catch (_) {
        stillAdmin = false;
      }
      if (!stillAdmin) {
        await FirebaseAuth.instance.signOut();
      }
      home = stillAdmin
          ? const AdminDashboardScreen()
          : const AdminLoginScreen(firebaseReady: true);
    } else {
      home = const AdminLoginScreen(firebaseReady: true);
    }
  }

  runApp(AdminApp(home: home));
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SA Listings Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.red,
        useMaterial3: true,
      ),
      home: home,
    );
  }
}
