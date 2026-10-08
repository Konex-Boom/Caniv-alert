import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../services/location_service.dart';
import '../../services/supabase_service.dart';
import '../../utils/constants.dart';
import '../../widgets/report_card.dart';
import '../auth/login_screen.dart';
import '../shared/map_screen.dart';
import 'manage_report_screen.dart';

/// Écran 9 — Tableau de bord administrateur (Statistiques & Gestion)
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  double? _myLat;
  double? _myLng;
  bool _isLocatingPosition = false;
  StreamSubscription<Map<String, dynamic>>? _newReportSub;
  Timer? _pollingTimer;
  int _lastReportCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<ReportProvider>().loadReports(isAdmin: true);
      if (mounted)
        _lastReportCount = context.read<ReportProvider>().allReports.length;
      _subscribeToNewReports();
      _startPolling();
    });
  }

  /// Backup par polling : vérifie toutes les 10s si de nouveaux signalements sont arrivés
  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (!mounted) return;
      final reportProvider = context.read<ReportProvider>();
      await reportProvider.loadReports(isAdmin: true);

      if (!mounted) return;
      final currentCount = reportProvider.allReports.length;
      if (_lastReportCount > 0 && currentCount > _lastReportCount) {
        final newCount = currentCount - _lastReportCount;
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("🚨 $newCount nouveau(x) signalement(s) détecté(s)"),
            backgroundColor: AppConstants.dangerRed,
            duration: const Duration(seconds: 4),
          ),
        );
      }
      _lastReportCount = currentCount;
    });
  }

  void _subscribeToNewReports() {
    debugPrint("🔔 [AdminDashboard] Démarrage de l'abonnement Realtime...");
    _newReportSub?.cancel();
    _newReportSub = SupabaseService.instance.onNewReportInsert.listen((
      newReport,
    ) async {
      if (!mounted) return;
      debugPrint(
        "🚨 [AdminDashboard] Nouveau signalement reçu ! ID: ${newReport['id']}",
      );
      // 1. Rafraîchir la liste des signalements
      final reportProvider = context.read<ReportProvider>();
      await reportProvider.loadReports(isAdmin: true);

      // 2. Afficher une alerte visuelle
      if (!mounted) return;

      final rawObs = newReport['observation']?.toString() ?? '';
      final title = rawObs.isEmpty
          ? "Nouveau signalement"
          : (rawObs.length > 30 ? '${rawObs.substring(0, 30)}...' : rawObs);
      final status = newReport['status']?.toString() ?? "En attente";
      final id = newReport['id']?.toString();

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "🚨 ALERTE : $title ($status)",
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: AppConstants.dangerRed,
          action: SnackBarAction(
            label: "VOIR",
            textColor: Colors.white,
            onPressed: () {
              if (id != null) {
                // Trouver le signalement et ouvrir l'écran de gestion
                final reports = context.read<ReportProvider>().allReports;
                final report = reports.firstWhere(
                  (r) => r.id == id,
                  orElse: () => reports.first,
                );
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ManageReportScreen(report: report),
                  ),
                );
              }
            },
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    });
  }

  @override
  void dispose() {
    _newReportSub?.cancel();
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleSync() async {
    final reportProvider = context.read<ReportProvider>();
    final result = await reportProvider.triggerSync();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success
            ? AppConstants.accentGreen
            : AppConstants.warningOrange,
      ),
    );
  }

  Future<void> _handleLogout() async {
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    context.read<ReportProvider>().resetSession();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  /// Active/désactive le tri "À côté de moi" (du plus proche au plus loin)
  Future<void> _toggleNearMe() async {
    if (_myLat != null && _myLng != null) {
      setState(() {
        _myLat = null;
        _myLng = null;
      });
      return;
    }

    setState(() => _isLocatingPosition = true);
    final position = await LocationService.instance.getCurrentLocation();
    if (!mounted) return;

    if (position == null) {
      setState(() => _isLocatingPosition = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Position indisponible : active le GPS et autorise la localisation.",
          ),
        ),
      );
      return;
    }

    setState(() {
      _myLat = position.latitude;
      _myLng = position.longitude;
      _isLocatingPosition = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final reportProvider = context.watch<ReportProvider>();
    final admin = authProvider.currentUser;
    final stats = reportProvider.stats;
    final currentFilter = reportProvider.statusFilter;

    // Liste affichée : triée par distance si "À côté de moi" est actif
    final List reports = reportProvider.allReports;
    final List displayed;
    if (_myLat != null && _myLng != null) {
      displayed = [...reports]
        ..sort((a, b) {
          final da = LocationService.distanceBetween(
            lat1: a.latitude,
            lng1: a.longitude,
            lat2: _myLat!,
            lng2: _myLng!,
          );
          final db = LocationService.distanceBetween(
            lat1: b.latitude,
            lng1: b.longitude,
            lat2: _myLat!,
            lng2: _myLng!,
          );
          return da.compareTo(db);
        });
    } else {
      displayed = reports;
    }

    return Scaffold(
      backgroundColor: AppConstants.backgroundLight,
      appBar: AppBar(
        title: const Text("Espace Administrateur"),
        actions: [
          // Accès direct à la carte
          IconButton(
            tooltip: "Voir la carte",
            icon: const Icon(Icons.map_rounded),
            onPressed: () {
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const MapScreen()));
            },
          ),
          // Synchronisation
          IconButton(
            tooltip: "Synchroniser",
            icon: reportProvider.isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Icon(Icons.sync_rounded),
            onPressed: reportProvider.isSyncing ? null : _handleSync,
          ),
          // Déconnexion
          IconButton(
            tooltip: "Déconnexion",
            icon: const Icon(Icons.logout_rounded),
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await reportProvider.loadReports(isAdmin: true);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Bandeau Administrateur
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
                decoration: const BoxDecoration(
                  color: AppConstants.primaryDarkBlue,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(24),
                    bottomRight: Radius.circular(24),
                  ),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 22,
                      backgroundColor: AppConstants.primaryBlue,
                      child: Icon(
                        Icons.admin_panel_settings_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Connecté en tant qu'administrateur",
                          style: TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          admin?.name ?? "Service Technique",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // 2. Grille des Statistiques (Total, En attente, Vérifiés, En traitement, Résolus, Rejetés)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Statistiques des signalements",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppConstants.primaryDarkBlue,
                      ),
                    ),
                    Text(
                      "${stats['total'] ?? 0} au total",
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _buildStatBox(
                          title: "Total",
                          count: (stats['total'] ?? 0).toString(),
                          color: AppConstants.primaryDarkBlue,
                          icon: Icons.analytics_rounded,
                        ),
                        const SizedBox(width: 10),
                        _buildStatBox(
                          title: "En attente",
                          count: (stats['pending'] ?? 0).toString(),
                          color: AppConstants.warningOrange,
                          icon: Icons.hourglass_empty_rounded,
                        ),
                        const SizedBox(width: 10),
                        _buildStatBox(
                          title: "Vérifiés",
                          count: (stats['verified'] ?? 0).toString(),
                          color: AppConstants.primaryBlue,
                          icon: Icons.verified_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _buildStatBox(
                          title: "En traitement",
                          count: (stats['processing'] ?? 0).toString(),
                          color: const Color(0xFF6366F1),
                          icon: Icons.engineering_rounded,
                        ),
                        const SizedBox(width: 10),
                        _buildStatBox(
                          title: "Résolus",
                          count: (stats['resolved'] ?? 0).toString(),
                          color: AppConstants.accentGreen,
                          icon: Icons.check_circle_rounded,
                        ),
                        const SizedBox(width: 10),
                        _buildStatBox(
                          title: "Rejetés",
                          count: (stats['rejected'] ?? 0).toString(),
                          color: AppConstants.dangerRed,
                          icon: Icons.cancel_rounded,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // 3. Filtre par statut
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  "Filtrer la liste des signalements",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.primaryDarkBlue,
                  ),
                ),
              ),
              const SizedBox(height: 8),

              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _buildFilterChip(
                      "all",
                      "Tous (${stats['total'] ?? 0})",
                      currentFilter,
                    ),
                    _buildFilterChip(
                      AppConstants.statusPending,
                      "En attente (${stats['pending'] ?? 0})",
                      currentFilter,
                    ),
                    _buildFilterChip(
                      AppConstants.statusVerified,
                      "Vérifiés (${stats['verified'] ?? 0})",
                      currentFilter,
                    ),
                    _buildFilterChip(
                      AppConstants.statusProcessing,
                      "En traitement (${stats['processing'] ?? 0})",
                      currentFilter,
                    ),
                    _buildFilterChip(
                      AppConstants.statusResolved,
                      "Résolus (${stats['resolved'] ?? 0})",
                      currentFilter,
                    ),
                    _buildFilterChip(
                      AppConstants.statusRejected,
                      "Rejetés (${stats['rejected'] ?? 0})",
                      currentFilter,
                    ),
                    _buildNearMeChip(),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Bandeau d'information du tri par proximité
              if (_myLat != null && _myLng != null)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Row(
                    children: [
                      Icon(
                        Icons.near_me_rounded,
                        size: 15,
                        color: AppConstants.accentGreen,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          "Signalements triés du plus proche au plus éloigné de vous.",
                          style: TextStyle(
                            fontSize: 12,
                            color: AppConstants.accentGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_myLat != null && _myLng != null) const SizedBox(height: 8),

              // 4. Liste des signalements
              if (reports.isEmpty)
                Container(
                  margin: const EdgeInsets.all(20),
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppConstants.borderSubtle),
                  ),
                  child: const Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.filter_list_off_rounded,
                          size: 48,
                          color: Color(0xFFCBD5E1),
                        ),
                        SizedBox(height: 10),
                        Text(
                          "Aucun signalement pour ce filtre.",
                          style: TextStyle(
                            color: AppConstants.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: displayed.length,
                  itemBuilder: (context, index) {
                    final report = displayed[index];
                    final int? distanceMeters =
                        (_myLat != null && _myLng != null)
                        ? LocationService.distanceBetween(
                            lat1: report.latitude,
                            lng1: report.longitude,
                            lat2: _myLat!,
                            lng2: _myLng!,
                          ).round()
                        : null;
                    return ReportCard(
                      report: report,
                      distanceMeters: distanceMeters,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ManageReportScreen(report: report),
                          ),
                        );
                      },
                    );
                  },
                ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatBox({
    required String title,
    required String count,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppConstants.borderSubtle),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 6),
            Text(
              count,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                color: AppConstants.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNearMeChip() {
    final bool active = _myLat != null && _myLng != null;

    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: FilterChip(
        label: Text(
          _isLocatingPosition
              ? "Localisation..."
              : active
              ? "À côté de moi ✓"
              : "À côté de moi",
        ),
        avatar: _isLocatingPosition
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.near_me_rounded, size: 16),
        selected: active,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: active ? FontWeight.bold : FontWeight.w500,
          color: active ? Colors.white : AppConstants.textPrimary,
        ),
        selectedColor: AppConstants.accentGreen,
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: active
                ? AppConstants.accentGreen
                : AppConstants.borderSubtle,
          ),
        ),
        onSelected: (_) => _toggleNearMe(),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label, String currentFilter) {
    final isSelected = currentFilter == value;

    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? Colors.white : AppConstants.textPrimary,
        ),
        selectedColor: AppConstants.primaryDarkBlue,
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isSelected
                ? AppConstants.primaryDarkBlue
                : AppConstants.borderSubtle,
          ),
        ),
        onSelected: (_) {
          context.read<ReportProvider>().setStatusFilter(value);
        },
      ),
    );
  }
}
