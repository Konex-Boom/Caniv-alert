import 'package:flutter/material.dart';
import '../utils/constants.dart';

/// Badge arrondi affichant le niveau d'obstruction du caniveau
class ObstructionBadge extends StatelessWidget {
  final String level;

  const ObstructionBadge({super.key, required this.level});

  @override
  Widget build(BuildContext context) {
    Color color;
    switch (level) {
      case AppConstants.obstructionLow:
        color = const Color(0xFF10B981); // Vert
        break;
      case AppConstants.obstructionMedium:
        color = const Color(0xFFF59E0B); // Orange
        break;
      case AppConstants.obstructionHigh:
        color = const Color(0xFFEF4444); // Rouge
        break;
      default:
        color = AppConstants.textSecondary;
    }

    final label = AppConstants.obstructionLabel(level);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            "Obstruction: $label",
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
