import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

/// PLACEHOLDER — replaced by `flutterfire configure` (see README.md).
/// Until then, Firebase init fails gracefully and the app shows a setup hint.
abstract final class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'Firebase is not configured yet. From this folder run:\n'
      '  flutterfire configure\n'
      'See ../README.md (Firebase setup).',
    );
  }
}
