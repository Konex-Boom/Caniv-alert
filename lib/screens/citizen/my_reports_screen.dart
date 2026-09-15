import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/report_card.dart';
import '../shared/report_detail_screen.dart';
import 'new_report_screen.dart';

/// Écran 7 — Mes signalements
/// Design moderne cohérent avec CitizenHomeScreen
class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<double> _fadeIn;

  String _selectedFilter = 'all'; // all | pending | processing | resolved

  @override
  void initState() {
    super.initState();

    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeIn = CurvedAnimation(parent: _entryController, curve: Curves.easeOut);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadUserReports();
      _entryController.forward();
    });
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  void _loadUserReports() {
    final user = context.read<AuthProvider>().currentUser;
    if (user != null) {
      context.read<ReportProvider>().loadReports(userId: user.id);
    }
  }

  Future<void> _handleSync() async {
    final res = await context.read<ReportProvider>().triggerSync();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              res.success ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(res.message)),
          ],
        ),
        backgroundColor:
            res.success ? AppConstants.accentGreen : AppConstants.warningOrange,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  List get _filteredReports {
    final reportProvider = context.read<ReportProvider>();
    final reports = reportProvider.userReports;

    switch (_selectedFilter) {
      case 'pending':
        return reports.where((r) => r.status == AppConstants.statusPending).toList();
      case 'processing':
        return reports
            .where((r) =>
                r.status == AppConstants.statusProcessing ||
                r.status == AppConstants.statusVerified)
            .toList();
      case 'resolved':
        return reports.where((r) => r.status == AppConstants.statusResolved).toList();
      default:
        return reports;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportProvider = context.watch<ReportProvider>();
    final reports = reportProvider.userReports;
    final filtered = _filteredReports;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: AppConstants.primaryDarkBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "Mes signalements",
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
        ),
        actions: [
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
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const NewReportScreen()),
        ),
        backgroundColor: AppConstants.accentGreen,
        foregroundColor: Colors.white,
        elevation: 6,
        icon: const Icon(Icons.add_a_photo_rounded, color: Colors.white),
        label: const Text(
          "Nouveau",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        color: AppConstants.primaryBlue,
        onRefresh: () async => _loadUserReports(),
        child: FadeTransition(
          opacity: _fadeIn,
          child: reports.isEmpty
              ? _buildEmptyState()
              : Column(
                  children: [
                    // ─── Barre de filtres ───
                    _buildFilterBar(reports.length),

                    // ─── Liste ───
                    Expanded(
                      child: filtered.isEmpty
                          ? _buildNoResults()
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final report = filtered[index];
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: ReportCard(
                                    report: report,
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ReportDetailScreen(report: report),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // BARRE DE FILTRES
  // ─────────────────────────────────────────────

  Widget _buildFilterBar(int total) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildFilterChip(
              label: "Tous",
              count: total,
              value: 'all',
              color: AppConstants.primaryBlue,
            ),
            const SizedBox(width: 8),
            _buildFilterChip(
              label: "En attente",
              value: 'pending',
              color: AppConstants.warningOrange,
            ),
            const SizedBox(width: 8),
            _buildFilterChip(
              label: "En cours",
              value: 'processing',
              color: const Color(0xFF6366F1),
            ),
            const SizedBox(width: 8),
            _buildFilterChip(
              label: "Résolus",
              value: 'resolved',
              color: AppConstants.accentGreen,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required String value,
    required Color color,
    int? count,
  }) {
    final isSelected = _selectedFilter == value;

    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color : const Color(0xFFE2E8F0),
            width: 1.2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.30),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : AppConstants.textPrimary,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.25)
                      : color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  count.toString(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: isSelected ? Colors.white : color,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // ÉTAT VIDE
  // ─────────────────────────────────────────────

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.12),
        Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppConstants.primaryBlue.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.inbox_rounded,
                  size: 60,
                  color: AppConstants.primaryBlue,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                "Aucun signalement",
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppConstants.primaryDarkBlue,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "Vous n'avez pas encore envoyé de signalement de caniveau.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppConstants.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const NewReportScreen()),
                ),
                icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                label: const Text("Créer un signalement"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.accentGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNoResults() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_alt_off_rounded,
              size: 48,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            const Text(
              "Aucun résultat pour ce filtre",
              style: TextStyle(
                fontSize: 14,
                color: AppConstants.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}