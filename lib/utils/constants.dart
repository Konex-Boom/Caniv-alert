import 'package:flutter/material.dart';

/// Constantes globales de l'application Caniv'Alert
class AppConstants {
  // Informations de base
  static const String appName = "Caniv'Alert";
  static const String appTagline = "Ensemble pour un environnement sain et sans inondation";

  // Configuration Supabase
  static const String supabaseUrl = 'https://wnjssxcmfglqemjdujzh.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InduanNzeGNtZmdscWVtamR1anpoIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODg5NDg0NTYsImV4cCI6MjEwNDUyNDQ1Nn0.VEKv3SzPLxgPTMrzhXacn6OaqLKf2qwXe8gv0tT6qzU';

// Configuration IA (OpenRouter - modèles gratuits)
  // Clé injectée au build pour rester hors du dépôt :
  //   flutter run --dart-define=OPENROUTER_API_KEY=sk-or-v1-xxxx
  // Modèle fixe (si le slug change/expire, remplace-le) -> 'meta-llama/llama-3.3-70b-instruct:free'
  // 'openrouter/free' : routeur auto qui choisit automatiquement un modèle gratuit disponible
  static const String openRouterApiKey =
      String.fromEnvironment('OPENROUTER_API_KEY', defaultValue: '');
  static const String openRouterModel = 'openrouter/free';

  // Palette de couleurs imposee : Bleu fonce, Vert, Blanc
  static const Color primaryDarkBlue = Color(0xFF0B2545);
  static const Color primaryBlue = Color(0xFF134074);
  static const Color accentGreen = Color(0xFF10B981);
  static const Color lightGreen = Color(0xFFD1FAE5);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color backgroundLight = Color(0xFFF4F6F9);
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color borderSubtle = Color(0xFFE2E8F0);
  static const Color dangerRed = Color(0xFFEF4444);
  static const Color warningOrange = Color(0xFFF59E0B);

  // Niveaux d'obstruction
  static const String obstructionLow = 'low';
  static const String obstructionMedium = 'medium';
  static const String obstructionHigh = 'high';

  // Statuts des signalements
  static const String statusPending = 'pending';
  static const String statusVerified = 'verified';
  static const String statusProcessing = 'processing';
  static const String statusResolved = 'resolved';
  static const String statusRejected = 'rejected';

  // Libelles en francais pour les niveaux d'obstruction
  static String obstructionLabel(String level) {
    switch (level) {
      case obstructionLow:
        return 'Faible';
      case obstructionMedium:
        return 'Moyen';
      case obstructionHigh:
        return 'Élevé';
      default:
        return level;
    }
  }

  // Libelles en francais pour les statuts
  static String statusLabel(String status) {
    switch (status) {
      case statusPending:
        return 'En attente';
      case statusVerified:
        return 'Vérifié';
      case statusProcessing:
        return 'En traitement';
      case statusResolved:
        return 'Résolu';
      case statusRejected:
        return 'Rejeté';
      default:
        return status;
    }
  }

  // Couleur associee au statut
  static Color statusColor(String status) {
    switch (status) {
      case statusPending:
        return warningOrange;
      case statusVerified:
        return primaryBlue;
      case statusProcessing:
        return const Color(0xFF6366F1); // Indigo
      case statusResolved:
        return accentGreen;
      case statusRejected:
        return dangerRed;
      default:
        return textSecondary;
    }
  }
}
