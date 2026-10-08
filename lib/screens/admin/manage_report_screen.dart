import '../../widgets/local_photo.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/report_model.dart';
import '../../models/intervention_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/obstruction_badge.dart';
import '../../widgets/status_badge.dart';

/// Écran 10 — Gestion d'un signalement par l'Administrateur
class ManageReportScreen extends StatefulWidget {
  final ReportModel report;

  const ManageReportScreen({super.key, required this.report});

  @override
  State<ManageReportScreen> createState() => _ManageReportScreenState();
}

class _ManageReportScreenState extends State<ManageReportScreen> {
  late ReportModel _currentReport;
  List<InterventionModel> _interventions = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _currentReport = widget.report;
    _loadInterventions();
  }

  Future<void> _loadInterventions() async {
    final list = await context.read<ReportProvider>().getInterventions(
      _currentReport.id,
    );
    if (mounted) {
      setState(() {
        _interventions = list;
      });
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    setState(() {
      _isLoading = true;
    });

    try {
      await context.read<ReportProvider>().updateReportStatus(
        _currentReport.id,
        newStatus,
      );
      setState(() {
        _currentReport = _currentReport.copyWith(
          status: newStatus,
          updatedAt: DateTime.now(),
        );
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Statut mis à jour : ${AppConstants.statusLabel(newStatus)}",
          ),
          backgroundColor: AppConstants.accentGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Erreur : $e"),
          backgroundColor: AppConstants.dangerRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showResolveDialog() {
    final commentController = TextEditingController();
    DateTime selectedDate = DateTime.now();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppConstants.accentGreen,
                  ),
                  SizedBox(width: 8),
                  Text("Marquer comme résolu", style: TextStyle(fontSize: 16)),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Date de l'intervention :",
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime(2023),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) {
                          setDialogState(() {
                            selectedDate = picked;
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_month_rounded, size: 16),
                      label: Text(
                        DateFormat('dd/MM/yyyy').format(selectedDate),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      "Rapport / Commentaire (facultatif) :",
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: commentController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: "Facultatif — Ex: Équipe technique dépêchée sur place. Curage de 15 mètres de caniveau.",
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text("Annuler"),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final adminId =
                        context.read<AuthProvider>().currentUser?.id ?? 'admin';
                    Navigator.of(dialogContext).pop();

                    setState(() {
                      _isLoading = true;
                    });

                    final comment = commentController.text.trim();
                    if (comment.isNotEmpty) {
                      // Résolu + trace d'intervention (date + rapport)
                      await context.read<ReportProvider>().addIntervention(
                        reportId: _currentReport.id,
                        adminId: adminId,
                        comment: comment,
                        interventionDate: selectedDate,
                        newStatus: AppConstants.statusResolved,
                      );
                    } else {
                      // Résolution rapide sans détail
                      await context.read<ReportProvider>().updateReportStatus(
                        _currentReport.id,
                        AppConstants.statusResolved,
                      );
                    }

                    if (!context.mounted) return;

                    setState(() {
                      _currentReport = _currentReport.copyWith(
                        status: AppConstants.statusResolved,
                      );
                    });

                    if (comment.isNotEmpty) {
                      await _loadInterventions();
                    }

                    if (!context.mounted) return;
                    setState(() {
                      _isLoading = false;
                    });

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Signalement marqué comme résolu."),
                        backgroundColor: AppConstants.accentGreen,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.accentGreen,
                  ),
                  child: const Text("Marquer comme résolu"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Feuille d'actions administratives (défini selon le statut actuel)
  void _showActionsBottomSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppConstants.backgroundLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  "Actions Administrateur",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.primaryDarkBlue,
                  ),
                ),
              ),
              const Divider(height: 1),
              // 1. Vérifier (En attente -> Vérifié)
              if (_currentReport.status == AppConstants.statusPending)
                ListTile(
                  leading: const Icon(
                    Icons.verified_rounded,
                    color: AppConstants.primaryBlue,
                  ),
                  title: const Text("Vérifier le signalement"),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _updateStatus(AppConstants.statusVerified);
                  },
                ),
              // 2. Marquer comme résolu (avec détail d'intervention facultatif)
              if (_currentReport.status != AppConstants.statusResolved)
                ListTile(
                  leading: const Icon(
                    Icons.check_circle_rounded,
                    color: AppConstants.accentGreen,
                  ),
                  title: const Text("Marquer comme « Résolu »"),
                  subtitle: const Text(
                    "Résoudre + rapport de l'intervention (facultatif)",
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _showResolveDialog();
                  },
                ),
              // 4. Rejeter (rejet possible après vérification ou directement)
              if (_currentReport.status != AppConstants.statusRejected &&
                  _currentReport.status != AppConstants.statusResolved)
                ListTile(
                  leading: const Icon(
                    Icons.cancel_rounded,
                    color: AppConstants.dangerRed,
                  ),
                  title: const Text(
                    "Rejeter le signalement",
                    style: TextStyle(color: AppConstants.dangerRed),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _updateStatus(AppConstants.statusRejected);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPhotoWidget(String photoPath) {
    if (photoPath.isEmpty) {
      return Container(
        height: 180,
        color: const Color(0xFFE2E8F0),
        child: const Center(
          child: Icon(
            Icons.broken_image,
            size: 40,
            color: AppConstants.textSecondary,
          ),
        ),
      );
    }
    if (photoPath.startsWith('http')) {
      return Image.network(
        photoPath,
        height: 200,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            const Center(child: Icon(Icons.broken_image)),
      );
    }
    return LocalPhoto(
      photoPath,
      height: 200,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) =>
          const Center(child: Icon(Icons.broken_image)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd/MM/yyyy à HH:mm');

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {},
      child: Scaffold(
        backgroundColor: AppConstants.backgroundLight,
        appBar: AppBar(title: const Text("Gestion du signalement")),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Photo
              _buildPhotoWidget(_currentReport.photo),

              Padding(
                padding: const EdgeInsets.all(18.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Statut actuel + Niveau
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        StatusBadge(status: _currentReport.status),
                        ObstructionBadge(
                          level: _currentReport.obstructionLevel,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Observation
                    const Text(
                      "Observation du citoyen :",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _currentReport.observation.isNotEmpty
                          ? _currentReport.observation
                          : "Aucune observation spécifiée.",
                      style: const TextStyle(fontSize: 14, height: 1.3),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Reçu le ${dateFormat.format(_currentReport.createdAt)}",
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // ==========================================
                    // ACTIONS ADMINISTRATEUR (Cycle imposé)
                    // ==========================================
                    const Text(
                      "Actions Administrateur",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppConstants.primaryDarkBlue,
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (_isLoading)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _showActionsBottomSheet,
                          icon: const Icon(Icons.playlist_add_check_rounded),
                          label: const Text("Actions"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppConstants.primaryDarkBlue,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),

                    // Historique des interventions
                    const Divider(),
                    const SizedBox(height: 10),
                    const Text(
                      "Historique des interventions",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppConstants.primaryDarkBlue,
                      ),
                    ),
                    const SizedBox(height: 8),

                    if (_interventions.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12.0),
                        child: Text(
                          "Aucune intervention enregistrée pour ce caniveau.",
                          style: TextStyle(
                            color: AppConstants.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _interventions.length,
                        itemBuilder: (context, index) {
                          final item = _interventions[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Row(
                                        children: [
                                          Icon(
                                            Icons.build_circle,
                                            size: 16,
                                            color: AppConstants.primaryBlue,
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            "Intervention réalisée",
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        DateFormat('dd/MM/yyyy')
                                            .format(item.interventionDate),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppConstants.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    item.comment,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
