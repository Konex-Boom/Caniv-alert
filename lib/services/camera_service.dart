import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// Service de capture photo et sélection d'image
class CameraService {
  CameraService._internal();
  static final CameraService instance = CameraService._internal();

  final ImagePicker _picker = ImagePicker();

  /// Prendre une photo avec l'appareil photo du téléphone
  Future<String?> takePhoto() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      return photo == null
          ? null
          : 'data:image/jpeg;base64,${base64Encode(await photo.readAsBytes())}';
    } catch (e) {
      debugPrint("Erreur lors de la prise de photo: $e");
      return null;
    }
  }

  /// Choisir une photo depuis la galerie du téléphone
  Future<String?> pickFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      return image == null
          ? null
          : 'data:image/jpeg;base64,${base64Encode(await image.readAsBytes())}';
    } catch (e) {
      debugPrint("Erreur lors du choix d'image: $e");
      return null;
    }
  }
}
