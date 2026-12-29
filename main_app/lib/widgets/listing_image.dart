import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/storage_service.dart';

/// Displays a listing image from:
/// - an inline `data:image/...;base64,...` URI (Firebase Spark / card-free mode),
/// - an overflow `media:{listingId}/{mediaId}` Firestore sub-collection ref
///   (used for Paid 20-image listings to stay under the 1 MiB doc limit), or
/// - a normal `http(s)://` URL.
class ListingImage extends StatelessWidget {
  const ListingImage({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
    this.errorBuilder,
    this.loadingBuilder,
  });

  final String source;
  final BoxFit fit;
  final ImageErrorWidgetBuilder? errorBuilder;
  final ImageLoadingBuilder? loadingBuilder;

  static final Map<int, Uint8List> _decodedCache = <int, Uint8List>{};
  static const int _maxCacheEntries = 100;

  static Uint8List? _decodeDataUri(String uri) {
    final key = uri.hashCode;
    final cached = _decodedCache[key];
    if (cached != null) return cached;
    final comma = uri.indexOf(',');
    if (comma < 0 || comma + 1 >= uri.length) return null;
    try {
      final bytes = base64Decode(uri.substring(comma + 1));
      if (_decodedCache.length >= _maxCacheEntries) {
        _decodedCache.remove(_decodedCache.keys.first);
      }
      _decodedCache[key] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Widget _buildDataUri(BuildContext context, String uri) {
    final bytes = _decodeDataUri(uri);
    if (bytes == null) {
      return errorBuilder?.call(context, 'Invalid image data', null) ??
          const Icon(Icons.broken_image_outlined);
    }
    return Image.memory(
      bytes,
      fit: fit,
      gaplessPlayback: true,
      errorBuilder: errorBuilder ??
          (_, __, ___) => const Icon(Icons.broken_image_outlined),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (source.startsWith('data:')) {
      return _buildDataUri(context, source);
    }

    if (source.startsWith('media:')) {
      return FutureBuilder<String?>(
        future: StorageService.resolveMediaUri(source),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }
          final uri = snap.data;
          if (uri == null || uri.isEmpty) {
            return errorBuilder?.call(context, 'Image unavailable', null) ??
                const Icon(Icons.broken_image_outlined);
          }
          return _buildDataUri(context, uri);
        },
      );
    }

    return Image.network(
      source,
      fit: fit,
      errorBuilder: errorBuilder ??
          (_, __, ___) => const Icon(Icons.broken_image_outlined),
      loadingBuilder: loadingBuilder,
    );
  }
}
