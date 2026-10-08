import '../../widgets/local_photo.dart';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../services/camera_service.dart';
import '../../services/location_service.dart';
import '../../services/supabase_service.dart';
import '../../services/sync_service.dart';
import '../../utils/constants.dart';

/// Écran 5 — Nouveau signalement
/// Design moderne avec sections numérotées
class NewReportScreen extends StatefulWidget {
  const NewReportScreen({super.key});

  @override
  State<NewReportScreen> createState() => _NewReportScreenState();
}

class _NewReportScreenState extends State<NewReportScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _observationController = TextEditingController();

  String? _photoPath;
  double? _latitude;
  double? _longitude;
  bool _isLoadingGps = false;
  String _selectedObstruction = AppConstants.obstructionMedium;

  late final AnimationController _entryController;
  late final Animation<double> _fadeIn;

  @override
  void initState() {
    super.initState();

    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeIn = CurvedAnimation(parent: _entryController, curve: Curves.easeOut);

    _fetchGpsCoordinates();
    _entryController.forward();
  }

  @override
  void dispose() {
    _observationController.dispose();
    _entryController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // Actions
  // ─────────────────────────────────────────────

  Future<void> _fetchGpsCoordinates() async {
    setState(() => _isLoadingGps = true);

    final Position? position = await LocationService.instance
        .getCurrentLocation();

    if (!mounted) return;

    setState(() {
      _isLoadingGps = false;
      if (position != null) {
        _latitude = position.latitude;
        _longitude = position.longitude;
      } else {
        _latitude = null;
        _longitude = null;
      }
    });
  }

  Future<void> _takePhoto() async {
    final path = await CameraService.instance.takePhoto();
    if (mounted && path != null) {
      setState(() => _photoPath = path);
    }
  }

  Future<void> _pickFromGallery() async {
    final path = await CameraService.instance.pickFromGallery();
    if (mounted && path != null) {
      setState(() => _photoPath = path);
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_latitude == null || _longitude == null) {
      _showSnack(
        "Les coordonnées GPS sont nécessaires. Veuillez actualiser le GPS.",
        AppConstants.warningOrange,
      );
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final reportProvider = context.read<ReportProvider>();
    final userId = authProvider.currentUser?.id;
    if (userId == null) return;

    try {
      await reportProvider.createReport(
        userId: userId,
        photo: _photoPath ?? '',
        latitude: _latitude!,
        longitude: _longitude!,
        obstructionLevel: _selectedObstruction,
        observation: _observationController.text,
      );

      if (!mounted) return;

      // Le push vers Supabase est asynchrone : on affiche l'état du réseau
      final online = await SyncService.instance.isOnline();
      if (!mounted) return;
      final willSync = online && SupabaseService.instance.isConfigured;

      _showSnack(
        willSync
            ? "Signalement enregistré ! Synchronisation vers le serveur en cours..."
            : "Signalement enregistré localement (Hors ligne). Il sera synchronisé automatiquement dès le retour d'Internet.",
        willSync ? AppConstants.accentGreen : AppConstants.warningOrange,
        duration: const Duration(seconds: 4),
      );

      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      _showSnack("Erreur d'enregistrement : $e", AppConstants.dangerRed);
    }
  }

  void _showSnack(
    String message,
    Color color, {
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
        duration: duration,
      ),
    );
  }

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final reportProvider = context.watch<ReportProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: AppConstants.primaryDarkBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "Nouveau signalement",
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeIn,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ─── Étape 1 : Photo ───
                _buildSectionTitle(
                  "1",
                  "Photo du caniveau",
                  "Ajoutez une photo nette du caniveau obstrué",
                ),
                const SizedBox(height: 12),
                _buildPhotoSection(),
                const SizedBox(height: 24),

                // ─── Étape 2 : Position ───
                _buildSectionTitle(
                  "2",
                  "Position GPS",
                  "Récupérée automatiquement",
                ),
                const SizedBox(height: 12),
                _buildGpsSection(),
                const SizedBox(height: 24),

                // ─── Étape 3 : Niveau ───
                _buildSectionTitle(
                  "3",
                  "Niveau d'obstruction",
                  "Sélectionnez le niveau correspondant",
                ),
                const SizedBox(height: 12),
                _buildObstructionSection(),
                const SizedBox(height: 24),

                // ─── Étape 4 : Observation ───
                _buildSectionTitle(
                  "4",
                  "Observation / Détails",
                  "Décrivez ce que vous observez",
                ),
                const SizedBox(height: 12),
                _buildObservationSection(),
                const SizedBox(height: 28),

                // ─── Bouton d'envoi ───
                _buildSubmitButton(reportProvider.isLoading),
                const SizedBox(height: 14),

                // ─── Note hors ligne ───
                _buildOfflineNote(),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // TITRE DE SECTION
  // ─────────────────────────────────────────────

  Widget _buildSectionTitle(String number, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF134074), Color(0xFF0B5394)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: AppConstants.primaryBlue.withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppConstants.primaryDarkBlue,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppConstants.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────
  // SECTION PHOTO
  // ─────────────────────────────────────────────

  Widget _buildPhotoSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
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
          // Aperçu
          Container(
            width: double.infinity,
            height: 200,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
            ),
            child: _photoPath != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        LocalPhoto(_photoPath!, fit: BoxFit.cover),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: GestureDetector(
                            onTap: () => setState(() => _photoPath = null),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppConstants.primaryBlue.withValues(
                            alpha: 0.10,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 38,
                          color: AppConstants.primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        "Aucune photo sélectionnée",
                        style: TextStyle(
                          color: AppConstants.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),

          // Boutons
          Row(
            children: [
              Expanded(
                child: _buildPhotoButton(
                  icon: Icons.camera_alt_rounded,
                  label: "Prendre photo",
                  onTap: _takePhoto,
                  isPrimary: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildPhotoButton(
                  icon: Icons.photo_library_outlined,
                  label: "Galerie",
                  onTap: _pickFromGallery,
                  isPrimary: false,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isPrimary,
  }) {
    return Material(
      color: isPrimary ? AppConstants.primaryDarkBlue : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: isPrimary
                ? null
                : Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: isPrimary ? Colors.white : AppConstants.primaryDarkBlue,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isPrimary
                      ? Colors.white
                      : AppConstants.primaryDarkBlue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // SECTION GPS
  // ─────────────────────────────────────────────

  Widget _buildGpsSection() {
    final hasGps = _latitude != null && _longitude != null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasGps
              ? AppConstants.accentGreen.withValues(alpha: 0.35)
              : const Color(0xFFE2E8F0),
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
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: hasGps
                  ? AppConstants.accentGreen.withValues(alpha: 0.12)
                  : AppConstants.primaryBlue.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              hasGps
                  ? Icons.location_on_rounded
                  : Icons.location_searching_rounded,
              color: hasGps
                  ? AppConstants.accentGreen
                  : AppConstants.primaryBlue,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _isLoadingGps
                ? const Row(
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 10),
                      Text(
                        "Acquisition satellite...",
                        style: TextStyle(fontSize: 13),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasGps ? "Position acquise ✓" : "Position inconnue",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: hasGps
                              ? AppConstants.accentGreen
                              : AppConstants.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Lat : ${_latitude?.toStringAsFixed(5) ?? '--'}",
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppConstants.textSecondary,
                          fontFamily: 'monospace',
                        ),
                      ),
                      Text(
                        "Lon : ${_longitude?.toStringAsFixed(5) ?? '--'}",
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppConstants.textSecondary,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
          ),
          IconButton(
            tooltip: "Rafraîchir le GPS",
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppConstants.primaryBlue,
            ),
            onPressed: _isLoadingGps ? null : _fetchGpsCoordinates,
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // SECTION NIVEAU D'OBSTRUCTION
  // ─────────────────────────────────────────────

  Widget _buildObstructionSection() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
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
          _buildObstructionOption(
            level: AppConstants.obstructionLow,
            title: "Faible",
            subtitle: "Déchets épars, l'eau s'écoule encore",
            icon: Icons.water_drop_outlined,
            color: const Color(0xFF10B981),
          ),
          Divider(height: 1, color: Colors.grey.shade100),
          _buildObstructionOption(
            level: AppConstants.obstructionMedium,
            title: "Moyen",
            subtitle: "Obstruction partielle, risque d'inondation",
            icon: Icons.warning_amber_rounded,
            color: const Color(0xFFF59E0B),
          ),
          Divider(height: 1, color: Colors.grey.shade100),
          _buildObstructionOption(
            level: AppConstants.obstructionHigh,
            title: "Élevé",
            subtitle: "Caniveau totalement bouché ou débordant",
            icon: Icons.dangerous_outlined,
            color: const Color(0xFFEF4444),
          ),
        ],
      ),
    );
  }

  Widget _buildObstructionOption({
    required String level,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    final isSelected = _selectedObstruction == level;

    return InkWell(
      onTap: () => setState(() => _selectedObstruction = level),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.06)
              : Colors.transparent,
        ),
        child: Row(
          children: [
            // Icône
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: isSelected
                    ? color.withValues(alpha: 0.15)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: isSelected ? color : const Color(0xFF94A3B8),
                size: 22,
              ),
            ),
            const SizedBox(width: 14),

            // Texte
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? color : AppConstants.primaryDarkBlue,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppConstants.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),

            // Radio
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? color : Colors.transparent,
                border: Border.all(
                  color: isSelected ? color : const Color(0xFFCBD5E1),
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 14,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // SECTION OBSERVATION
  // ─────────────────────────────────────────────

  Widget _buildObservationSection() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextFormField(
        controller: _observationController,
        maxLines: 4,
        maxLength: 500,
        decoration: const InputDecoration(
          hintText: "Décrivez les types de déchets (plastiques, gravats, sable) et repères visuels...",
          hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
          border: InputBorder.none,
          contentPadding: EdgeInsets.all(16),
          counterStyle: TextStyle(
            fontSize: 11,
            color: AppConstants.textSecondary,
          ),
        ),
        validator: (val) {
          if (val == null || val.trim().isEmpty) {
            return "Veuillez ajouter une brève description.";
          }
          if (val.trim().length < 3) {
            return "Description trop courte.";
          }
          return null;
        },
      ),
    );
  }

  // ─────────────────────────────────────────────
  // BOUTON D'ENVOI
  // ─────────────────────────────────────────────

  Widget _buildSubmitButton(bool isLoading) {
    return SizedBox(
      height: 56,
      child: ElevatedButton(
        onPressed: isLoading ? null : _handleSubmit,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Ink(
          decoration: BoxDecoration(
            gradient: isLoading
                ? const LinearGradient(
                    colors: [Color(0xFF6B8199), Color(0xFF6B8199)],
                  )
                : const LinearGradient(
                    colors: [Color(0xFF2F855A), Color(0xFF276749)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: isLoading
                ? []
                : [
                    BoxShadow(
                      color: const Color(0xFF2F855A).withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          child: Center(
            child: isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.send_rounded, color: Colors.white, size: 20),
                      SizedBox(width: 10),
                      Text(
                        "Envoyer le signalement",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildOfflineNote() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppConstants.primaryBlue.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.offline_pin_rounded,
            size: 16,
            color: AppConstants.primaryBlue,
          ),
          SizedBox(width: 8),
          Flexible(
            child: Text(
              " ",
              style: TextStyle(
                fontSize: 11.5,
                color: AppConstants.primaryBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
