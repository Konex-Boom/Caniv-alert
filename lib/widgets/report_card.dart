import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/report_model.dart';
import '../services/location_service.dart';
import '../utils/constants.dart';
import 'obstruction_badge.dart';
import 'status_badge.dart';
import 'sync_badge.dart';

/// Carte de signalement réutilisable dans les listes
class ReportCard extends StatelessWidget {
  final ReportModel report;
  final VoidCallback onTap;
  final int? distanceMeters;

  const ReportCard({
    super.key,
    required this.report,
    required this.onTap,
    this.distanceMeters,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd/MM/yyyy à HH:mm');
    final formattedDate = dateFormat.format(report.createdAt);
    final bool isNear = distanceMeters != null && distanceMeters! < 2000;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isNear
              ? AppConstants.accentGreen.withValues(alpha: 0.6)
              : AppConstants.borderSubtle,
          width: isNear ? 1.5 : 0.8,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Aperçu de la photo
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 90,
                  height: 90,
                  color: const Color(0xFFE2E8F0),
                  child: _buildPhotoWidget(report.photo),
                ),
              ),
              const SizedBox(width: 14),

              // Informations textuelles
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Statut + Indicateur Synchro
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        StatusBadge(status: report.status),
                        SyncBadge(isSynced: report.isSynced),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Niveau d'obstruction
                    ObstructionBadge(level: report.obstructionLevel),
                    const SizedBox(height: 6),

                    // Observation
                    Text(
                      report.observation.isNotEmpty
                          ? report.observation
                          : "Aucune observation renseignée.",
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppConstants.textPrimary,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Date & GPS
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 12,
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
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.near_me_rounded,
                            size: 13,
                            color: isNear
                                ? AppConstants.accentGreen
                                : AppConstants.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isNear
                                ? "Près de vous · ${LocationService.formatDistance(distanceMeters!.toDouble())}"
                                : LocationService.formatDistance(distanceMeters!.toDouble()),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  isNear ? FontWeight.bold : FontWeight.normal,
                              color: isNear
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
        ),
      ),
    );
  }

  Widget _buildPhotoWidget(String photoPath) {
    if (photoPath.isEmpty) {
      return const Center(
        child: Icon(
          Icons.camera_alt_outlined,
          color: AppConstants.textSecondary,
          size: 32,
        ),
      );
    }

    if (photoPath.startsWith('http')) {
      return Image.network(
        photoPath,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Center(
          child: Icon(Icons.broken_image_rounded, color: AppConstants.textSecondary),
        ),
      );
    }

    final file = File(photoPath);
    if (file.existsSync()) {
      return Image.file(
        file,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Center(
          child: Icon(Icons.broken_image_rounded, color: AppConstants.textSecondary),
        ),
      );
    }

    return const Center(
      child: Icon(Icons.image_not_supported_rounded, color: AppConstants.textSecondary),
    );
  }
}
