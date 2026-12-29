import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:shared/shared.dart';

/// Card-free (Firebase Spark) image encoder for listing pictures.
///
/// Supports BOTH Free (6 images) and Paid (up to 20 images) listings without
/// exceeding Firestore's 1 MiB document size limit:
/// - Images within the inline budget (first ~5–6 photos) are stored directly
///   as `data:image/jpeg;base64,...` inside the listing doc.
/// - Overflow images (for Paid listings up to 20 photos) are stored in
///   `listings/{listingId}/media/{mediaId}` and referenced by
///   `media:{listingId}/{mediaId}`.
///
/// No image moderation or content blocking is applied (Requirement 20).
class StorageService {
  StorageService([FirebaseFirestore? db])
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const int _maxInlineBytes = 90 * 1024;
  static const int _maxOverflowBytes = 220 * 1024;

  static const List<(int maxSide, int quality)> _compressionSteps = [
    (1024, 68),
    (960, 58),
    (800, 52),
    (640, 48),
    (480, 40),
    (360, 32),
  ];

  static final Map<String, String> _mediaCache = <String, String>{};

  Future<String> _compressToDataUri(File file, int maxBytes, int index) async {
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
          if (bytes.length <= maxBytes) {
            return 'data:image/jpeg;base64,${base64Encode(bytes)}';
          }
        }
      } catch (_) {
        // Try next compression step.
      }
    }

    if (best != null && best.length <= maxBytes + 30 * 1024) {
      return 'data:image/jpeg;base64,${base64Encode(best)}';
    }

    final raw = await file.readAsBytes();
    if (raw.length <= maxBytes) {
      return 'data:image/jpeg;base64,${base64Encode(raw)}';
    }

    throw StateError(
      'Image ${index + 1} is too large to save '
      '(could not compress under ${(maxBytes / 1024).round()} KB). Try a smaller photo.',
    );
  }

  /// Uploads/encodes one image. If [storeInSubcollection] is true (used when
  /// uploading beyond the inline document budget for Paid 20-image listings),
  /// saves to `listings/{listingId}/media/{mediaId}` and returns a `media:` ref.
  Future<String> uploadListingImage({
    required File file,
    required String advertiserUid,
    required String listingId,
    required int index,
    bool storeInSubcollection = false,
  }) async {
    final dataUri = await _compressToDataUri(
      file,
      storeInSubcollection ? _maxOverflowBytes : _maxInlineBytes,
      index,
    );

    if (!storeInSubcollection) {
      return dataUri;
    }

    final ref = _db
        .collection(Collections.listings)
        .doc(listingId)
        .collection(Collections.media)
        .doc();
    await ref.set({
      'dataUri': dataUri,
      'advertiserUid': advertiserUid,
      'index': index,
      'createdAt': FieldValue.serverTimestamp(),
    });
    final mediaRef = 'media:$listingId/${ref.id}';
    _mediaCache[mediaRef] = dataUri;
    return mediaRef;
  }

  /// Loads a `media:{listingId}/{mediaId}` reference into a data URI.
  static Future<String?> resolveMediaUri(String mediaRef) async {
    final cached = _mediaCache[mediaRef];
    if (cached != null) return cached;
    if (!mediaRef.startsWith('media:')) return null;
    final path = mediaRef.substring('media:'.length);
    final parts = path.split('/');
    if (parts.length != 2) return null;
    try {
      final snap = await FirebaseFirestore.instance
          .collection(Collections.listings)
          .doc(parts[0])
          .collection(Collections.media)
          .doc(parts[1])
          .get();
      final uri = snap.data()?['dataUri'] as String?;
      if (uri != null && uri.isNotEmpty) {
        _mediaCache[mediaRef] = uri;
      }
      return uri;
    } catch (_) {
      return null;
    }
  }

  /// Deletes overflow `media:` document; no-op for inline `data:` URIs.
  Future<void> deleteByUrl(String url) async {
    if (!url.startsWith('media:')) return;
    final path = url.substring('media:'.length);
    final parts = path.split('/');
    if (parts.length != 2) return;
    try {
      await _db
          .collection(Collections.listings)
          .doc(parts[0])
          .collection(Collections.media)
          .doc(parts[1])
          .delete();
      _mediaCache.remove(url);
    } catch (_) {}
  }
}
