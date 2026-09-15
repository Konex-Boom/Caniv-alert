import 'dart:async';
import 'package:flutter/foundation.dart';
import '../database/db_helper.dart';
import '../models/intervention_model.dart';
import '../services/supabase_service.dart';
import '../services/sync_service.dart';

/// Dépôt pour la gestion des interventions administratives
class InterventionRepository {
  final DBHelper _dbHelper = DBHelper.instance;
  final SupabaseService _supabaseService = SupabaseService.instance;
  final SyncService _syncService = SyncService.instance;

  /// Enregistre une nouvelle intervention pour un signalement.
  /// Sauvegarde locale immédiate + push Supabase EN ARRIÈRE-PLAN (non bloquant).
  Future<InterventionModel> addIntervention({
    required String reportId,
    required String adminId,
    required String comment,
    required DateTime interventionDate,
  }) async {
    final now = DateTime.now();
    final newId = 'int_${now.millisecondsSinceEpoch}';

    final intervention = InterventionModel(
      id: newId,
      reportId: reportId,
      adminId: adminId,
      comment: comment.trim(),
      interventionDate: interventionDate,
      createdAt: now,
      isSynced: false,
    );

    // Sauvegarde locale SQLite (arrive tout de suite en local, statut mis à jour)
    await _dbHelper.insertIntervention(intervention);

    // Push vers Supabase en tâche de fond (ne bloque jamais l'interface)
    try {
      final isOnline = await _syncService.isOnline();
      if (isOnline && _supabaseService.isConfigured) {
        unawaited(_pushInBackground(intervention));
      }
    } catch (_) {
      // La synchronisation automatique reprendra cette intervention plus tard
    }

    return intervention;
  }

  /// Push d'une intervention vers Supabase en tâche de fond.
  Future<void> _pushInBackground(InterventionModel intervention) async {
    try {
      final pushed = await _supabaseService.pushIntervention(intervention);
      if (pushed) {
        await _dbHelper.markInterventionAsSynced(intervention.id);
      }
    } catch (e) {
      debugPrint("⚠️ [InterventionRepository] Push en arrière-plan échoué : $e");
    }
  }

  /// Récupère la liste des interventions liées à un signalement
  Future<List<InterventionModel>> getInterventionsForReport(String reportId) async {
    return await _dbHelper.getInterventionsByReportId(reportId);
  }
}
