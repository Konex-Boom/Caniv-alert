import 'package:flutter/material.dart';
import '../utils/constants.dart';

/// Indicateur visuel du statut de synchronisation (Hors ligne / Synchronisé)
class SyncBadge extends StatelessWidget {
  final bool isSynced;

  const SyncBadge({super.key, required this.isSynced});

  @override
  Widget build(BuildContext context) {
    if (isSynced) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppConstants.lightGreen,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_done_rounded, size: 13, color: AppConstants.accentGreen),
            SizedBox(width: 4),
            Text(
              "Synchronisé",
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF047857),
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_upload_outlined, size: 13, color: AppConstants.warningOrange),
            SizedBox(width: 4),
            Text(
              "À synchroniser",
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFFB45309),
              ),
            ),
          ],
        ),
      );
    }
  }
}
