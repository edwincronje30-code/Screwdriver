import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Card-free (Firebase Spark) image encoder for listing pictures.
///
/// Instead of requiring Cloud Storage for Firebase (Blaze plan / card),
/// each picture is compressed to <= ~95 KB JPEG and stored inline as a
/// `data:image/jpeg;base64,...` URI right inside the listing document.
/// 6 images × <= 95 KB raw ≈ <= 760 KB base64, safely under Firestore's
/// 1 MiB document limit — and images work offline in the Black Book too.
///
/// If you later move to Firebase Storage or Cloudflare R2, replace only
/// this class; [ListingImage] already supports both `data:` and `http(s)://`.
class StorageService {
  StorageService();

  static const int _maxImageBytes = 95 * 1024; // ~127 KB once base64-encoded

  static const List<(int maxSide, int quality)> _compressionSteps = [
    (1024, 68),
    (960, 58),
    (800, 52),
    (640, 48),
    (480, 40),
    (360, 32),
  ];

  /// Compresses [file] to fit safely inside a Firestore document and
  /// returns a `data:image/jpeg;base64,...` URI.
  Future<String> uploadListingImage({
    required File file,
    required String advertiserUid,
    required String listingId,
    required int index,
  }) async {
    Uint8List? best;
    for (final (maxSide, quality) in _compressionSteps) {
      try {
        final bytes = await FlutterImageCompress.compressWithFile(
          file.absolute.path,
          minWidth: maxSide,
          minHeight: maxSide,
          quality: quality,
          format: CompressFormat.jpeg,
        );
        if (bytes != null && bytes.isNotEmpty) {
          if (best == null || bytes.length < best.length) {
            best = bytes;
          }
          if (bytes.length <= _maxImageBytes) {
            return 'data:image/jpeg;base64,${base64Encode(bytes)}';
          }
        }
      } catch (_) {
        // Try the next step or raw fallback below.
      }
    }

    if (best != null && best.length <= 105 * 1024) {
      return 'data:image/jpeg;base64,${base64Encode(best)}';
    }

    final raw = await file.readAsBytes();
    if (raw.length <= _maxImageBytes) {
      return 'data:image/jpeg;base64,${base64Encode(raw)}';
    }

    throw StateError(
      'Image ${index + 1} is too large to save on the free plan '
      '(could not compress under 100 KB). Try cropping or choosing a smaller photo.',
    );
  }

  /// No-op for inline `data:` URIs (removed when the listing document saves).
  Future<void> deleteByUrl(String url) async {}
}
