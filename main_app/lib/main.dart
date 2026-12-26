import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import 'data/local_store.dart';
import 'firebase_options.dart';
import 'screens/home_screen.dart';

/// SA Listings — main (public) app.
/// Firebase init is guarded so the app still runs (locations, favorite
/// locations and Black Book are local) before `flutterfire configure`.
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SA Listings',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0B6E4F),
        useMaterial3: true,
      ),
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
  }
}
