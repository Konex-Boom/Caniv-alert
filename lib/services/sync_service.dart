import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../database/db_helper.dart';
import 'supabase_service.dart';

/// États possibles du processus de synchronisation
enum SyncStatus {
  idle, // En attente / Inactif
  checking, // Vérification du réseau
  syncing, // Synchronisation en cours (push/pull)
  success, // Synchronisation achevée avec succès
  error, // Erreur survenue pendant la synchronisation
  offline, // Aucune connexion Internet
}

/// Résultat détaillé d'une tentative de synchronisation
class SyncResult {
  final bool success;
  final int syncedReports;
  final int syncedInterventions;
  final String message;
  final DateTime timestamp;

  SyncResult({
    required this.success,
    required this.syncedReports,
    required this.syncedInterventions,
    required this.message,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

/// ============================================================================
/// SERVICE DE SYNCHRONISATION OFFLINE-FIRST — CANIV'ALERT
/// ============================================================================
/// Assure la synchronisation bidirectionnelle entre la base locale SQLite (DBHelper)
/// et le backend cloud Supabase (SupabaseService).
/// Détecte automatiquement le retour du réseau (Wi-Fi / Données mobiles) pour
/// pousser les données créées hors ligne.
class SyncService {
  // Singleton pattern
  SyncService._internal();
  static final SyncService instance = SyncService._internal();

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  // Notifiers réactifs pour mettre à jour l'UI en direct
  final ValueNotifier<SyncStatus> statusNotifier = ValueNotifier<SyncStatus>(
    SyncStatus.idle,
  );
  final ValueNotifier<SyncResult?> lastResultNotifier =
      ValueNotifier<SyncResult?>(null);

  /// Démarre l'écouteur automatique de connectivité réseau
  void startAutoSyncListener({Function()? onSyncCompleted}) {
    _subscription?.cancel();
    _subscription = _connectivity.onConnectivityChanged.listen((results) async {
      final isOnlineNow = results.any((r) => r != ConnectivityResult.none);
      if (isOnlineNow && !_isSyncing) {
        debugPrint(
          "📶 [SyncService] Rétablissement de la connexion réseau détecté !",
        );
        debugPrint(
          "🚀 [SyncService] Lancement de la synchronisation automatique en tâche de fond...",
        );

        final result = await synchronize(isAuto: true);
        if (onSyncCompleted != null && result.success) {
          onSyncCompleted();
        }
      }
    });
  }

  /// Vérifie si l'appareil a actuellement un accès actif au réseau
  Future<bool> isOnline() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return results.any((r) => r != ConnectivityResult.none);
    } catch (e) {
      debugPrint("⚠️ [SyncService] Erreur checkConnectivity: $e");
      return false;
    }
  }

  /// Exécute le pipeline complet de synchronisation bidirectionnelle
  /// 1. Push des signalements locaux non synchronisés (avec upload photos)
  /// 2. Push des interventions locales non synchronisées
  /// 3. Pull des signalements distants depuis Supabase vers SQLite
  Future<SyncResult> synchronize({bool isAuto = false}) async {
    if (_isSyncing) {
      return SyncResult(
        success: false,
        syncedReports: 0,
        syncedInterventions: 0,
        message: "Une opération de synchronisation est déjà en cours.",
      );
    }

    _isSyncing = true;
    try {
      statusNotifier.value = SyncStatus.checking;

      // 1. Vérification de la connectivité réseau
      final online = await isOnline();
      if (!online) {
        statusNotifier.value = SyncStatus.offline;
        final res = SyncResult(
          success: false,
          syncedReports: 0,
          syncedInterventions: 0,
          message: "Aucune connexion Internet disponible. Les données sont conservées en sécurité dans SQLite.",
        );
        lastResultNotifier.value = res;
        return res;
      }

      // 2. Vérification de la configuration Supabase
      if (!SupabaseService.instance.isConfigured) {
        statusNotifier.value = SyncStatus.idle;
        final res = SyncResult(
          success: false,
          syncedReports: 0,
          syncedInterventions: 0,
          message: "Configuration Supabase manquante dans constants.dart (Mode local actif).",
        );
        lastResultNotifier.value = res;
        return res;
      }

      statusNotifier.value = SyncStatus.syncing;
      int syncedReportsCount = 0;
      int syncedInterventionsCount = 0;

      try {
        final db = DBHelper.instance;
        final sb = SupabaseService.instance;
        final user = sb.client?.auth.currentUser;
        if (user == null) throw StateError('Connectez-vous pour synchroniser.');
        final isAdmin = user.appMetadata['role'] == 'admin';

        // -----------------------------------------------------------------------
        // ÉTAPE 1 : PUSH LOCAL -> DISTANT (Signalements créés hors ligne)
        // -----------------------------------------------------------------------
        final unsyncedReports = (await db.getUnsyncedReports())
            .where((r) => r.userId == user.id || isAdmin)
            .toList();
        debugPrint(
          "📤 [SyncService] ${unsyncedReports.length} signalement(s) local(aux) à synchroniser vers Supabase.",
        );

        for (final report in unsyncedReports) {
          final pushed = await sb.pushReport(report);
          if (pushed) {
            syncedReportsCount++;
          }
        }

        // -----------------------------------------------------------------------
        // ÉTAPE 2 : PUSH LOCAL -> DISTANT (Interventions créées hors ligne)
        // -----------------------------------------------------------------------
        final unsyncedInterventions = (await db.getUnsyncedInterventions())
            .where((i) => i.adminId == user.id)
            .toList();
        debugPrint(
          "📤 [SyncService] ${unsyncedInterventions.length} intervention(s) locale(s) à synchroniser vers Supabase.",
        );

        for (final intervention in unsyncedInterventions) {
          final pushed = await sb.pushIntervention(intervention);
          if (pushed) {
            await db.markInterventionAsSynced(intervention.id);
            syncedInterventionsCount++;
          }
        }

        // -----------------------------------------------------------------------
        // ÉTAPE 3 : PULL DISTANT -> LOCAL (Téléchargement des données récentes)
        // -----------------------------------------------------------------------
        final remoteReports = await sb.fetchAllReports();
        for (final remoteReport in remoteReports) {
          // Sauvegarde ou fusion locale avec indicateur synchronisé
          await db.mergeRemoteReport(remoteReport);
        }

        final remainingReports = (await db.getUnsyncedReports())
            .where((r) => r.userId == user.id || isAdmin)
            .toList();
        final remainingInterventions = (await db.getUnsyncedInterventions())
            .where((i) => i.adminId == user.id)
            .toList();
        final complete =
            remainingReports.isEmpty && remainingInterventions.isEmpty;
        final successMsg =
            "Synchronisation réussie : $syncedReportsCount signalement(s) et $syncedInterventionsCount intervention(s) traités.";
        final message = complete
            ? successMsg
            : 'Synchronisation partielle : des données restent à envoyer.';
        debugPrint(message);

        final result = SyncResult(
          success: complete,
          syncedReports: syncedReportsCount,
          syncedInterventions: syncedInterventionsCount,
          message: message,
        );

        statusNotifier.value = complete ? SyncStatus.success : SyncStatus.error;
        lastResultNotifier.value = result;
        return result;
      } catch (e) {
        debugPrint(
          "❌ [SyncService] Erreur critique pendant la synchronisation : $e",
        );
        final result = SyncResult(
          success: false,
          syncedReports: syncedReportsCount,
          syncedInterventions: syncedInterventionsCount,
          message: "Échec de synchronisation : $e",
        );
        statusNotifier.value = SyncStatus.error;
        lastResultNotifier.value = result;
        return result;
      }
    } finally {
      _isSyncing = false;
      // Revenir à l'état idle après un court instant pour l'affichage visuel
      Future.delayed(const Duration(seconds: 4), () {
        if (statusNotifier.value == SyncStatus.success ||
            statusNotifier.value == SyncStatus.error) {
          statusNotifier.value = SyncStatus.idle;
        }
      });
    }
  }

  /// Libération des ressources de l'écouteur
  void dispose() {
    _subscription?.cancel();
  }
}
