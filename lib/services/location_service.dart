import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Service de gestion du GPS et des coordonnées géographiques
class LocationService {
  LocationService._internal();
  static final LocationService instance = LocationService._internal();

  /// Distance en mètres entre deux points géographiques (formule haversine)
  static double distanceBetween({
    required double lat1,
    required double lng1,
    required double lat2,
    required double lng2,
  }) {
    const Distance distance = Distance();
    return distance(
      LatLng(lat1, lng1),
      LatLng(lat2, lng2),
    );
  }

  /// Formate une distance en mètres pour l'affichage (ex: 850 m, 1,2 km)
  static String formatDistance(double meters) {
    if (meters < 1000) {
      return "${meters.round()} m";
    }
    final km = meters / 1000;
    return "${km.toStringAsFixed(1).replaceAll('.', ',')} km";
  }

  /// Récupère la position GPS actuelle de l'appareil
  Future<Position?> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    try {
      // 1. Vérifier si le service de localisation est activé
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint("Le service de localisation est désactivé.");
        return null;
      }

      // 2. Vérifier et demander les permissions
      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint("Les permissions de localisation sont refusées.");
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint("Les permissions de localisation sont définitivement refusées.");
        return null;
      }

      // 3. Obtenir la position actuelle avec un timeout de sécurité
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 8),
      );
    } catch (e) {
      debugPrint("Erreur lors de la récupération GPS: $e");
      // Tentative de récupération de la dernière position connue en secours
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  /// Coordonnées par défaut (Toliara, Madagascar) si le GPS est indisponible
  static const double defaultLatitude = -23.3500;
  static const double defaultLongitude = 43.6700;

  /// Dernière position connue de l'appareil (quasi instantané pour un affichage rapide)
  Future<Position?> getLastKnownPosition() async {
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (e) {
      debugPrint("Aucune dernière position connue : $e");
      return null;
    }
  }

  /// Flux de positions en direct (suivi GPS continu, mis à jour tous les ~5 m)
  Stream<Position> getPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    );
  }
}
