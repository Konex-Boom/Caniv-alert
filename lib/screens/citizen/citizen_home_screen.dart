import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/report_card.dart';
import '../auth/login_screen.dart';
import '../shared/map_screen.dart';
import '../shared/report_detail_screen.dart';
import 'my_reports_screen.dart';
import 'new_report_screen.dart';
import 'chat_assistant_screen.dart';

/// Écran 4 — Accueil Citoyen
class CitizenHomeScreen extends StatefulWidget {
  const CitizenHomeScreen({super.key});

  @override
  State<CitizenHomeScreen> createState() => _CitizenHomeScreenState();
}

class _CitizenHomeScreenState extends State<CitizenHomeScreen>
    with SingleTickerProviderStateMixin {
  // Controllers non-late pour éviter LateInitializationError
  AnimationController? _entryController;
  Animation<double>? _fadeIn;
  Animation<Offset>? _slideUp;

  @override
  void initState() {
    super.initState();

    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeIn = CurvedAnimation(
      parent: _entryController!,
      curve: Curves.easeOut,
    );
    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entryController!,
      curve: Curves.easeOutCubic,
    ));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = context.read<AuthProvider>().currentUser;
      if (user != null) {
        context.read<ReportProvider>().loadReports(userId: user.id);
      }
      _entryController?.forward();
    });
  }

  @override
  void dispose() {
    _entryController?.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // Handlers
  // ─────────────────────────────────────────────

  Future<void> _handleSync() async {
    final reportProvider = context.read<ReportProvider>();
    final result = await reportProvider.triggerSync();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              result.success
                  ? Icons.cloud_done_rounded
                  : Icons.cloud_off_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(result.message)),
          ],
        ),
        backgroundColor: result.success
            ? AppConstants.accentGreen
            : AppConstants.warningOrange,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _handleLogout() {
    context.read<AuthProvider>().logout();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "Bonjour";
    if (hour < 18) return "Bon apres-midi";
    return "Bonsoir";
  }

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final reportProvider = context.watch<ReportProvider>();
    final user = authProvider.currentUser;
    final reports = reportProvider.userReports;

    final pendingCount = reports
        .where((r) => r.status == AppConstants.statusPending)
        .length;
    final resolvedCount = reports
        .where((r) => r.status == AppConstants.statusResolved)
        .length;
    final inProgressCount = reports
        .where((r) =>
            r.status == AppConstants.statusProcessing ||
            r.status == AppConstants.statusVerified)
        .length;
    final unsyncedCount = reports.where((r) => !r.isSynced).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      body: RefreshIndicator(
        color: AppConstants.primaryBlue,
        onRefresh: () async {
          if (user != null) {
            await reportProvider.loadReports(userId: user.id);
          }
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            _buildSliverAppBar(
              user?.name ?? "Citoyen",
              unsyncedCount,
              reportProvider.isSyncing,
            ),
            SliverToBoxAdapter(
              child: _buildAnimatedContent(
                unsyncedCount: unsyncedCount,
                reports: reports,
                pendingCount: pendingCount,
                inProgressCount: inProgressCount,
                resolvedCount: resolvedCount,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnimatedContent({
    required int unsyncedCount,
    required List reports,
    required int pendingCount,
    required int inProgressCount,
    required int resolvedCount,
  }) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (unsyncedCount > 0) _buildSyncBanner(unsyncedCount),
        const SizedBox(height: 20),
        _buildActions(),
        const SizedBox(height: 28),
        _buildSectionTitle("Resume de mes signalements"),
        const SizedBox(height: 12),
        _buildStatsRow(
          reports.length,
          pendingCount,
          inProgressCount,
          resolvedCount,
        ),
        const SizedBox(height: 28),
        _buildSectionTitleWithAction(
          "Activites recentes",
          reports.isNotEmpty,
          () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const MyReportsScreen()),
          ),
        ),
        const SizedBox(height: 12),
        if (reports.isEmpty) _buildEmptyState() else _buildRecentList(reports),
        const SizedBox(height: 32),
      ],
    );

    // Guard : si les animations ne sont pas encore prêtes, on retourne le contenu brut
    if (_fadeIn == null || _slideUp == null) {
      return content;
    }

    return FadeTransition(
      opacity: _fadeIn!,
      child: SlideTransition(position: _slideUp!, child: content),
    );
  }

  // ─────────────────────────────────────────────
  // SLIVER APP BAR
  // ─────────────────────────────────────────────

  Widget _buildSliverAppBar(
    String userName,
    int unsyncedCount,
    bool isSyncing,
  ) {
    return SliverAppBar(
      expandedHeight: 170,
      pinned: true,
      elevation: 0,
      backgroundColor: AppConstants.primaryDarkBlue,
      automaticallyImplyLeading: false,
      actions: [
        IconButton(
          tooltip: "Synchroniser",
          icon: isSyncing
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.sync_rounded, color: Colors.white),
                    if (unsyncedCount > 0)
                      Positioned(
                        right: -4,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          decoration: const BoxDecoration(
                            color: AppConstants.warningOrange,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            unsyncedCount.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
          onPressed: isSyncing ? null : _handleSync,
        ),
        IconButton(
          tooltip: "Assistant IA",
          icon: const Icon(Icons.auto_awesome_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ChatAssistantScreen()),
          ),
        ),
        IconButton(
          tooltip: "Deconnexion",
          icon: const Icon(Icons.logout_rounded, color: Colors.white),
          onPressed: _handleLogout,
        ),
        const SizedBox(width: 4),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0B2545),
                    Color(0xFF134074),
                    Color(0xFF0D3060),
                  ],
                  stops: [0.0, 0.55, 1.0],
                ),
              ),
            ),
            Positioned(
              top: -80,
              right: -60,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppConstants.accentGreen.withValues(alpha: 0.30),
                      AppConstants.accentGreen.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 56, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: AppConstants.accentGreen,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppConstants.accentGreen
                                    .withValues(alpha: 0.4),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.person_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _greeting(),
                                style: const TextStyle(
                                  color: Color(0xFFB8CCE0),
                                  fontSize: 13,
                                  letterSpacing: 0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                userName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        "Ensemble pour un environnement sain",
                        style: TextStyle(
                          color: Color(0xFFB8CCE0),
                          fontSize: 11,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // BANDEAU SYNC
  // ─────────────────────────────────────────────

  Widget _buildSyncBanner(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppConstants.warningOrange.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppConstants.warningOrange.withValues(alpha: 0.30),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppConstants.warningOrange.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                color: AppConstants.warningOrange,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "$count signalement${count > 1 ? 's' : ''} en attente",
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF92400E),
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    "Synchronisation automatique a la reconnexion",
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: _handleSync,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                "Sync",
                style: TextStyle(
                  color: AppConstants.warningOrange,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // ACTIONS PRINCIPALES
  // ─────────────────────────────────────────────

  Widget _buildActions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          _buildMainActionButton(
            icon: Icons.add_a_photo_rounded,
            label: "Signaler un caniveau",
            subtitle: "Prenez une photo, localisez, envoyez",
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NewReportScreen()),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildSecondaryActionButton(
                  icon: Icons.map_rounded,
                  label: "Carte",
                  color: AppConstants.primaryBlue,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MapScreen()),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildSecondaryActionButton(
                  icon: Icons.list_alt_rounded,
                  label: "Mes signalements",
                  color: AppConstants.primaryDarkBlue,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const MyReportsScreen(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMainActionButton({
    required IconData icon,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF2F855A), Color(0xFF276749)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2F855A).withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 18,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSecondaryActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 16,
            horizontal: 12,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: color.withValues(alpha: 0.18),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // TITRES DE SECTION
  // ─────────────────────────────────────────────

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppConstants.primaryDarkBlue,
          letterSpacing: -0.2,
        ),
      ),
    );
  }

  Widget _buildSectionTitleWithAction(
    String title,
    bool showAction,
    VoidCallback onAction,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppConstants.primaryDarkBlue,
              letterSpacing: -0.2,
            ),
          ),
          if (showAction)
            GestureDetector(
              onTap: onAction,
              child: Row(
                children: [
                  const Text(
                    "Voir tout",
                    style: TextStyle(
                      color: AppConstants.primaryBlue,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppConstants.primaryBlue,
                    size: 18,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // STATS
  // ─────────────────────────────────────────────

  Widget _buildStatsRow(
    int total,
    int pending,
    int inProgress,
    int resolved,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _buildStatCard(
            label: "Total",
            value: total.toString(),
            icon: Icons.folder_open_rounded,
            color: AppConstants.primaryBlue,
          ),
          const SizedBox(width: 10),
          _buildStatCard(
            label: "Attente",
            value: pending.toString(),
            icon: Icons.hourglass_empty_rounded,
            color: AppConstants.warningOrange,
          ),
          const SizedBox(width: 10),
          _buildStatCard(
            label: "En cours",
            value: inProgress.toString(),
            icon: Icons.engineering_rounded,
            color: const Color(0xFF6366F1),
          ),
          const SizedBox(width: 10),
          _buildStatCard(
            label: "Resolus",
            value: resolved.toString(),
            icon: Icons.check_circle_rounded,
            color: AppConstants.accentGreen,
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: color.withValues(alpha: 0.15),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: color,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10,
                color: AppConstants.textSecondary,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // ETAT VIDE
  // ─────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppConstants.accentGreen.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.assignment_outlined,
                size: 40,
                color: AppConstants.accentGreen,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              "Aucun signalement pour le moment",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppConstants.primaryDarkBlue,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "Signalez un caniveau obstrue dans votre quartier pour commencer.",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppConstants.textSecondary,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            _buildMainActionButton(
              icon: Icons.add_a_photo_rounded,
              label: "Faire un signalement",
              subtitle: "Ca prend 30 secondes",
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NewReportScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // LISTE RECENTE
  // ─────────────────────────────────────────────

  Widget _buildRecentList(List reports) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: reports.take(4).map<Widget>((report) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ReportCard(
              report: report,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ReportDetailScreen(report: report),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}