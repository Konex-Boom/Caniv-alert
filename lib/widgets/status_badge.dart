import 'package:flutter/material.dart';
import '../utils/constants.dart';

/// Badge arrondi coloré affichant le statut d'un signalement
class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = AppConstants.statusColor(status);
    final label = AppConstants.statusLabel(status);

    IconData icon;
    switch (status) {
      case AppConstants.statusPending:
        icon = Icons.hourglass_empty_rounded;
        break;
      case AppConstants.statusVerified:
        icon = Icons.verified_rounded;
        break;
      case AppConstants.statusProcessing:
        icon = Icons.engineering_rounded;
        break;
      case AppConstants.statusResolved:
        icon = Icons.check_circle_rounded;
        break;
      case AppConstants.statusRejected:
        icon = Icons.cancel_rounded;
        break;
      default:
        icon = Icons.info_outline_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
