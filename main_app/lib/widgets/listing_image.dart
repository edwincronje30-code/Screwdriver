import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Displays a listing image from either:
/// - an inline `data:image/...;base64,...` URI (Firebase Spark / card-free mode), or
/// - a normal `http(s)://` URL (future external storage / Blaze mode).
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
  static const int _maxCacheEntries = 60;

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

  @override
  Widget build(BuildContext context) {
    if (source.startsWith('data:')) {
      final bytes = _decodeDataUri(source);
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

    return Image.network(
      source,
      fit: fit,
      errorBuilder: errorBuilder ??
          (_, __, ___) => const Icon(Icons.broken_image_outlined),
      loadingBuilder: loadingBuilder,
    );
  }
}
