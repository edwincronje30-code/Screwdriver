import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import 'data/app_session.dart';
import 'data/local_store.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';

/// SA Listings — main app.
///
/// Global theme dynamically switches background color:
/// - Guests & Free members: Lilac (`#E6D5F7`)
/// - Logged-in active Paid members/advertisers: Darker lilac (`#C39BE6`)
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

  AppSession.instance.init(firebaseReady: firebaseReady);

  SaLocationCatalog? locations;
  try {
    locations = await SaLocationCatalog.loadFromAsset();
  } catch (_) {
    locations = null;
  }

  final store = await LocalStore.create();

  runApp(
    MainApp(
      firebaseReady: firebaseReady,
      locations: locations,
      store: store,
    ),
  );
}

class MainApp extends StatelessWidget {
  const MainApp({
    super.key,
    required this.firebaseReady,
    required this.locations,
    required this.store,
  });

  final bool firebaseReady;
  final SaLocationCatalog? locations;
  final LocalStore store;

  ThemeData _buildTheme({required bool paidActive}) {
    final bgColor = Color(
      paidActive ? AppPalette.lilacPaidBackground : AppPalette.lilacBackground,
    );
    const seed = Color(AppPalette.seedColor);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: bgColor,
      canvasColor: bgColor,
      appBarTheme: AppBarTheme(
        backgroundColor: paidActive
            ? const Color(0xFF8F5EC4)
            : const Color(0xFFBDA0E0),
        foregroundColor: paidActive ? Colors.white : const Color(0xFF231138),
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: paidActive
            ? const Color(0xFFF3E8FF)
            : const Color(0xFFFAF5FF),
        elevation: 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppSession.instance.isPaidActive,
      builder: (context, paidActive, _) {
        return MaterialApp(
          title: 'SA Listings',
          debugShowCheckedModeBanner: false,
          theme: _buildTheme(paidActive: paidActive),
          home: locations == null
              ? const Scaffold(
                  body: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Could not load the South Africa locations dataset.\n'
                        'Reinstall the app or contact support.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                )
              : HomeScreen(
                  catalog: locations!,
                  store: store,
                  firebaseReady: firebaseReady,
                ),
        );
      },
    );
  }
}
