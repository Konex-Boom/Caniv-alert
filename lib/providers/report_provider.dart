import 'dart:async';

import 'package:flutter/material.dart';

import '../models/report_model.dart';
import '../models/intervention_model.dart';
import '../repositories/report_repository.dart';
import '../repositories/intervention_repository.dart';
import '../services/sync_service.dart';

/// Fournisseur d'état pour la gestion des signalements, interventions et synchronisation
class ReportProvider extends ChangeNotifier {
  final ReportRepository _reportRepository = ReportRepository();
  final InterventionRepository _interventionRepository =
      InterventionRepository();
  final SyncService _syncService = SyncService.instance;

  List<ReportModel> _allReports = [];
  List<ReportModel> _userReports = [];
  Map<String, int> _stats = {
    'total': 0,
    'pending': 0,
    'verified': 0,
    'processing': 0,
    'resolved': 0,
    'rejected': 0,
  };

  String? _activeUserId;
  bool _activeIsAdmin = false;

  String _statusFilter = 'all';
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _syncMessage;

  List<ReportModel> get allReports {
    if (_statusFilter == 'all') {
      return _allReports;
    }
    return _allReports.where((r) => r.status == _statusFilter).toList();
  }

  List<ReportModel> get userReports => _userReports;
  Map<String, int> get stats => _stats;
  String get statusFilter => _statusFilter;
  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get syncMessage => _syncMessage;

  int get unsyncedCount => {
    ..._allReports,
    ..._userReports,
  }.where((r) => !r.isSynced).map((r) => r.id).toSet().length;

  void resetSession() {
    _allReports = [];
    _userReports = [];
    _activeUserId = null;
    _activeIsAdmin = false;
    _statusFilter = 'all';
    _syncMessage = null;
    _stats = {
      'total': 0,
      'pending': 0,
      'verified': 0,
      'processing': 0,
      'resolved': 0,
      'rejected': 0,
    };
    notifyListeners();
  }

  /// Initialise la synchronisation automatique en arrière-plan
  void initAutoSync() {
    _syncService.lastResultNotifier.removeListener(_onSyncResult);
    _syncService.lastResultNotifier.addListener(_onSyncResult);
    _syncService.startAutoSyncListener();
  }

  void _onSyncResult() {
    if (_activeUserId != null || _activeIsAdmin) {
      unawaited(refreshData(userId: _activeUserId, isAdmin: _activeIsAdmin));
    }
  }

  @override
  void dispose() {
    _syncService.lastResultNotifier.removeListener(_onSyncResult);
    _syncService.dispose();
    super.dispose();
  }

  /// Met à jour le filtre de statut sur le tableau de bord admin
  void setStatusFilter(String filter) {
    _statusFilter = filter;
    notifyListeners();
  }

  /// Charge les signalements de l'utilisateur ou de l'admin
  Future<void> loadReports({String? userId, bool isAdmin = false}) async {
    if (_activeUserId != userId || _activeIsAdmin != isAdmin) resetSession();
    _activeUserId = userId;
    _activeIsAdmin = isAdmin;
    _isLoading = true;
    notifyListeners();

    try {
      if (isAdmin) {
        _allReports = await _reportRepository.getAllReports();
      }
      if (userId != null) {
        if (!isAdmin) {
          // Citoyen en ligne : pull distant pour récupérer les statuts
          // mis à jour par l'admin (résolu, rejeté, vérifié...)
          _allReports = await _reportRepository.getAllReports();
        }
        _userReports = await _reportRepository.getUserReports(userId);
      }
      await loadStats();
    } catch (e) {
      debugPrint("Erreur de chargement des signalements: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Charge les statistiques globales
  Future<void> loadStats() async {
    try {
      _stats = await _reportRepository.getStats();
      notifyListeners();
    } catch (e) {
      debugPrint("Erreur statistiques: $e");
    }
  }

  /// Rafraîchit les données actuelles
  Future<void> refreshData({String? userId, bool isAdmin = false}) async {
    await loadReports(userId: userId, isAdmin: isAdmin);
  }

  /// Création d'un nouveau signalement (avec prise en compte du mode hors ligne)
  Future<ReportModel> createReport({
    required String userId,
    required String photo,
    required double latitude,
    required double longitude,
    required String obstructionLevel,
    required String observation,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final report = await _reportRepository.createReport(
        userId: userId,
        photo: photo,
        latitude: latitude,
        longitude: longitude,
        obstructionLevel: obstructionLevel,
        observation: observation,
      );

      _userReports.insert(0, report);
      _allReports.insert(0, report);
      await loadStats();
      return report;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Mise à jour du statut d'un signalement par l'administrateur
  Future<void> updateReportStatus(String reportId, String newStatus) async {
    await _reportRepository.updateStatus(reportId, newStatus);

    // Mise à jour de la liste locale en mémoire
    final indexAll = _allReports.indexWhere((r) => r.id == reportId);
    if (indexAll != -1) {
      _allReports[indexAll] = _allReports[indexAll].copyWith(
        status: newStatus,
        updatedAt: DateTime.now(),
        isSynced: false,
      );
    }

    final indexUser = _userReports.indexWhere((r) => r.id == reportId);
    if (indexUser != -1) {
      _userReports[indexUser] = _userReports[indexUser].copyWith(
        status: newStatus,
        updatedAt: DateTime.now(),
        isSynced: false,
      );
    }

    await loadStats();
    notifyListeners();
  }

  /// Enregistrement d'une intervention administrative
  Future<InterventionModel> addIntervention({
    required String reportId,
    required String adminId,
    required String comment,
    required DateTime interventionDate,
    String? newStatus,
  }) async {
    final intervention = await _interventionRepository.addIntervention(
      reportId: reportId,
      adminId: adminId,
      comment: comment,
      interventionDate: interventionDate,
    );

    if (newStatus != null) {
      await updateReportStatus(reportId, newStatus);
    }

    notifyListeners();
    return intervention;
  }

  /// Récupère l'historique des interventions d'un signalement
  Future<List<InterventionModel>> getInterventions(String reportId) async {
    return await _interventionRepository.getInterventionsForReport(reportId);
  }

  /// Lancement manuel de la synchronisation SQLite <-> Supabase
  Future<SyncResult> triggerSync() async {
    _isSyncing = true;
    _syncMessage = "Synchronisation en cours...";
    notifyListeners();

    final result = await _syncService.synchronize();
    _syncMessage = result.message;
    _isSyncing = false;

    // Recharger les données locales fraîches après synchronisation
    await refreshData(userId: _activeUserId, isAdmin: _activeIsAdmin);

    notifyListeners();
    return result;
  }
}
