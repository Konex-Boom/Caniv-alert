import 'package:uuid/uuid.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../database/db_helper.dart';
import '../models/report_model.dart';
import '../services/supabase_service.dart';
import '../services/sync_service.dart';

/// Dépôt de données pour les signalements (Stratégie Offline-First)
class ReportRepository {
  final DBHelper _dbHelper = DBHelper.instance;
  final SupabaseService _supabaseService = SupabaseService.instance;
  final SyncService _syncService = SyncService.instance;

  /// Enregistre un nouveau signalement (localement d'abord, puis synchronise)
  Future<ReportModel> createReport({
    required String userId,
    required String photo,
    required double latitude,
    required double longitude,
    required String obstructionLevel,
    required String observation,
  }) async {
    final now = DateTime.now();
    final newId = const Uuid().v4();

    final report = ReportModel(
      id: newId,
      userId: userId,
      photo: photo,
      latitude: latitude,
      longitude: longitude,
      obstructionLevel: obstructionLevel,
      observation: observation.trim(),
      status: 'pending',
      createdAt: now,
      updatedAt: now,
      isSynced: false, // Hors ligne par défaut
    );

    // 1. Sauvegarde systématique et immédiate dans SQLite
    await _dbHelper.insertReport(report);

    // 2. Si connexion Internet active, push vers Supabase EN ARRIÈRE-PLAN
    //    (l'enregistrement local ne bloque jamais l'interface)
    try {
      final isOnline = await _syncService.isOnline();
      if (isOnline && _supabaseService.isConfigured) {
        unawaited(_syncService.synchronize());
      }
    } catch (_) {
      // Reste isSynced = false pour la synchronisation automatique ultérieure
    }

    return report;
  }

  /// Récupère tous les signalements pour l'administrateur.
  /// Si la connexion est active, rafraîchit d'abord depuis Supabase (PULL)
  /// pour afficher les nouveaux signalements d'autres appareils en temps réel.
  Future<List<ReportModel>> getAllReports() async {
    final isOnline = await _syncService.isOnline();
    if (isOnline && _supabaseService.isConfigured) {
      try {
        final remote = await _supabaseService.fetchAllReports();
        for (final report in remote) {
          await _dbHelper.mergeRemoteReport(report);
        }
      } catch (e) {
        debugPrint("⚠️ [ReportRepository] Pull distant indisponible : $e");
      }
    }
    return await _dbHelper.getAllReports();
  }

  /// Récupère les signalements d'un utilisateur spécifique
  Future<List<ReportModel>> getUserReports(String userId) async {
    return await _dbHelper.getReportsByUserId(userId);
  }

  /// Récupère le détail d'un signalement
  Future<ReportModel?> getReportById(String id) async {
    return await _dbHelper.getReportById(id);
  }

  /// Met à jour le statut d'un signalement (Admin).
  /// Mise à jour locale immédiate + push distant en arrière-plan (non bloquant).
  Future<void> updateStatus(String reportId, String status) async {
    await _dbHelper.updateReportStatus(reportId, status);

    try {
      final isOnline = await _syncService.isOnline();
      if (isOnline && _supabaseService.isConfigured) {
        unawaited(_syncService.synchronize());
      }
    } catch (_) {
      // La synchronisation automatique reprendra ce signalement plus tard
    }
  }

  /// Récupère les statistiques globales des signalements
  Future<Map<String, int>> getStats() async {
    return await _dbHelper.getReportStats();
  }
}
