import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

/// Firebase Storage uploads for listing pictures.
/// Path: listings/{advertiserUid}/{listingId}/{fileName}
/// Images are compressed (max 1600px, JPEG quality 70) before upload.
/// If compression fails the original file is uploaded instead.
class StorageService {
  StorageService([FirebaseStorage? storage])
      : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  Future<File> _compress(File file) async {
    try {
      final dir = await getTemporaryDirectory();
      final targetPath =
          '${dir.path}/compressed_${DateTime.now().microsecondsSinceEpoch}.jpg';
      final result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        targetPath,
        minWidth: 1600,
        minHeight: 1600,
        quality: 70,
        format: CompressFormat.jpeg,
      );
      // compressAndGetFile returns an XFile on current versions.
      return result == null ? file : File(result.path);
    } catch (_) {
      return file; // fall back to the original
    }
  }

  /// Compresses [file] and uploads it, returning the download URL.
  Future<String> uploadListingImage({
    required File file,
    required String advertiserUid,
    required String listingId,
    required int index,
  }) async {
    final compressed = await _compress(file);
    final ext = compressed.path.split('.').last.toLowerCase();
    // Timestamp in the name avoids overwriting an existing image_object
    // when pictures were removed from the middle of the list.
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final name = 'image_${index}_$stamp.${ext.isEmpty ? 'jpg' : ext}';
    final ref = _storage
        .ref('listings/$advertiserUid/$listingId/$name');
    await ref.putFile(
      compressed,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return ref.getDownloadURL();
  }

  /// Best-effort delete of a previously uploaded image by its URL.
  Future<void> deleteByUrl(String url) async {
    try {
      await _storage.refFromURL(url).delete();
    } catch (_) {
      // Already gone / never uploaded — ignore.
    }
  }
}
