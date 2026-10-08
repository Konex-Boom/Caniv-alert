import '../../widgets/local_photo.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../models/report_model.dart';
import '../../providers/report_provider.dart';
import '../../services/location_service.dart';
import '../../utils/constants.dart';
import '../../widgets/obstruction_badge.dart';
import '../../widgets/status_badge.dart';
import 'report_detail_screen.dart';

/// Écran 6 — Carte OpenStreetMap des signalements
class MapScreen extends StatefulWidget {
  final LatLng? initialCenter;

  const MapScreen({super.key, this.initialCenter});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();

  LatLng? _currentPosition;
  double? _accuracyRadius;
  bool _isLocating = false;
  StreamSubscription<Position>? _positionSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ReportProvider>().loadReports(isAdmin: true);
      _bootstrapLocation();
    });
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    super.dispose();
  }

  /// Affiche la position le plus vite possible puis la précise avec le vrai GPS
  Future<void> _bootstrapLocation() async {
    // 1. Dernière position connue : instantané, sans attendre le fix GPS
    final lastKnown = await LocationService.instance.getLastKnownPosition();
    if (lastKnown != null && mounted) {
      setState(() {
        _currentPosition = LatLng(lastKnown.latitude, lastKnown.longitude);
        _accuracyRadius = lastKnown.accuracy > 0 ? lastKnown.accuracy : 30;
      });
    }
    // 2. Vraie position GPS + recentrage (si une vraie fixe est obtenue)
    await _locateMe(autoCenter: true);
    // 3. Suivi GPS en direct : la pastille suit les déplacements en continu
    _startPositionStream();
  }

  /// Abonne la carte au flux de positions en temps réel
  void _startPositionStream() {
    _positionSub?.cancel();
    _positionSub = LocationService.instance.getPositionStream().listen(
      (position) {
        if (!mounted) return;
        setState(() {
          _currentPosition = LatLng(position.latitude, position.longitude);
          _accuracyRadius = position.accuracy;
        });
      },
      onError: (error) {
        debugPrint("⚠️ [MapScreen] Erreur suivi GPS : $error");
      },
    );
  }

  /// Obtient la position GPS actuelle et l'affiche sur la carte
  Future<void> _locateMe({bool autoCenter = true}) async {
    if (_isLocating) return;

    setState(() => _isLocating = true);
    try {
      final position = await LocationService.instance.getCurrentLocation();
      if (position == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "Position indisponible : active le GPS et autorise la localisation.",
              ),
            ),
          );
        }
        return;
      }

      final pos = LatLng(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() {
        _currentPosition = pos;
        _accuracyRadius = position.accuracy;
      });
      if (autoCenter) {
        _mapController.move(pos, 15.0);
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _handleMyLocationPressed() {
    if (_currentPosition != null) {
      _mapController.move(_currentPosition!, 15.0);
      return;
    }
    _locateMe(autoCenter: true);
  }

  void _showReportDetailsModal(BuildContext context, ReportModel report) {
    final dateFormat = DateFormat('dd/MM/yyyy à HH:mm');
    final formattedDate = dateFormat.format(report.createdAt);

    final double? distanceMeters = _currentPosition != null
        ? LocationService.distanceBetween(
            lat1: _currentPosition!.latitude,
            lng1: _currentPosition!.longitude,
            lat2: report.latitude,
            lng2: report.longitude,
          )
        : null;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Barre de glissement
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Photo miniature
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 80,
                      height: 80,
                      color: const Color(0xFFF1F5F9),
                      child: _buildPhotoWidget(report.photo),
                    ),
                  ),
                  const SizedBox(width: 14),

                  // Infos clés
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [StatusBadge(status: report.status)],
                        ),
                        const SizedBox(height: 6),
                        ObstructionBadge(level: report.obstructionLevel),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 11,
                              color: AppConstants.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              formattedDate,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppConstants.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        if (distanceMeters != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.near_me_rounded,
                                size: 13,
                                color: distanceMeters < 2000
                                    ? AppConstants.accentGreen
                                    : AppConstants.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                LocationService.formatDistance(distanceMeters),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: distanceMeters < 2000
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: distanceMeters < 2000
                                      ? AppConstants.accentGreen
                                      : AppConstants.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Observation
              const Text(
                "Observation :",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                report.observation.isNotEmpty
                    ? report.observation
                    : "Aucune observation spécifiée.",
                style: const TextStyle(
                  fontSize: 13,
                  color: AppConstants.textPrimary,
                ),
              ),
              const SizedBox(height: 18),

              // Bouton vers détails complets
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ReportDetailScreen(report: report),
                      ),
                    );
                  },
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text("Voir les détails complets"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryDarkBlue,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPhotoWidget(String photoPath) {
    if (photoPath.isEmpty) {
      return const Center(
        child: Icon(
          Icons.water_drop,
          color: AppConstants.accentGreen,
          size: 30,
        ),
      );
    }
    if (photoPath.startsWith('http')) {
      return Image.network(
        photoPath,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
      );
    }
    return LocalPhoto(
      photoPath,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) =>
          const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reportProvider = context.watch<ReportProvider>();
    final reports = reportProvider.allReports;

    // Centre initial par défaut (Toliara, Madagascar) ou le premier signalement
    LatLng center = widget.initialCenter ?? const LatLng(-23.3500, 43.6700);
    if (reports.isNotEmpty && widget.initialCenter == null) {
      center = LatLng(reports.first.latitude, reports.first.longitude);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Carte des caniveaux"),
        actions: [
          IconButton(
            tooltip: "Centrer sur la zone",
            icon: const Icon(Icons.my_location_rounded),
            onPressed: () {
              _mapController.move(center, 13.0);
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: 13.0,
              minZoom: 4.0,
              maxZoom: 18.0,
            ),
            children: [
              // Couche OpenStreetMap
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.caniv_alert',
              ),

              // Cercle de précision autour de ma position GPS
              if (_currentPosition != null && _accuracyRadius != null)
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: _currentPosition!,
                      radius: _accuracyRadius!.clamp(5.0, 200.0).toDouble(),
                      useRadiusInMeter: true,
                      color: const Color(0x1F1A73E8),
                      borderColor: const Color(0x661A73E8),
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),

              // Point bleu "Ma position"
              if (_currentPosition != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _currentPosition!,
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A73E8),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

              // Couche des Marqueurs de signalements
              MarkerLayer(
                markers: reports.map((report) {
                  Color pinColor;
                  switch (report.obstructionLevel) {
                    case AppConstants.obstructionHigh:
                      pinColor = AppConstants.dangerRed;
                      break;
                    case AppConstants.obstructionMedium:
                      pinColor = AppConstants.warningOrange;
                      break;
                    default:
                      pinColor = AppConstants.accentGreen;
                  }

                  return Marker(
                    point: LatLng(report.latitude, report.longitude),
                    width: 44,
                    height: 44,
                    child: GestureDetector(
                      onTap: () => _showReportDetailsModal(context, report),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: pinColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(6.0),
                              child: Icon(
                                Icons.warning_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),

          // Légende flottante en haut de carte
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Card(
              color: Colors.white.withValues(alpha: 0.95),
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildLegendItem(AppConstants.accentGreen, "Faible"),
                    _buildLegendItem(AppConstants.warningOrange, "Moyen"),
                    _buildLegendItem(AppConstants.dangerRed, "Élevé"),
                    Text(
                      "${reports.length} point(s)",
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppConstants.primaryDarkBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Bouton flottant "Ma position"
          Positioned(
            right: 14,
            bottom: 18,
            child: FloatingActionButton(
              heroTag: 'map_mylocation',
              tooltip: "Ma position",
              onPressed: _isLocating ? null : _handleMyLocationPressed,
              backgroundColor: AppConstants.primaryDarkBlue,
              foregroundColor: Colors.white,
              child: _isLocating
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.my_location_rounded, size: 24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
