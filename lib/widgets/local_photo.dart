import 'dart:convert';

import 'package:flutter/material.dart';

import 'local_photo_stub.dart'
    if (dart.library.io) 'local_photo_io.dart'
    as platform;

/// Supports persistent byte images, legacy native files, and browser blob URLs.
class LocalPhoto extends StatelessWidget {
  final String path;
  final BoxFit? fit;
  final double? width;
  final double? height;
  final ImageErrorWidgetBuilder? errorBuilder;
  const LocalPhoto(
    this.path, {
    super.key,
    this.fit,
    this.width,
    this.height,
    this.errorBuilder,
  });
  @override
  Widget build(BuildContext context) {
    if (path.startsWith('data:')) {
      try {
        return Image.memory(
          base64Decode(path.split(',').last),
          fit: fit,
          width: width,
          height: height,
          errorBuilder: errorBuilder,
        );
      } catch (_) {
        return const Icon(Icons.broken_image);
      }
    }
    return Image(
      image: platform.provider(path),
      fit: fit,
      width: width,
      height: height,
      errorBuilder: errorBuilder,
    );
  }
}
