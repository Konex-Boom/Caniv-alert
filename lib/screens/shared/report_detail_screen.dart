import '../../widgets/local_photo.dart';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../models/report_model.dart';
import '../../models/intervention_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/report_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/obstruction_badge.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/sync_badge.dart';
import '../admin/manage_report_screen.dart';

/// Écran 8 — Détail d'un signalement
class ReportDetailScreen extends StatefulWidget {
  final ReportModel report;

  const ReportDetailScreen({super.key, required this.report});

  @override
  State<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends State<ReportDetailScreen> {
  late ReportModel _currentReport;
  List<InterventionModel> _interventions = [];
  bool _isLoadingInterventions = false;

  @override
  void initState() {
    super.initState();
    _currentReport = widget.report;
    _fetchInterventions();
  }

  Future<void> _fetchInterventions() async {
    setState(() {
      _isLoadingInterventions = true;
    });

    final list = await context.read<ReportProvider>().getInterventions(
      _currentReport.id,
    );

    if (!mounted) return;

    setState(() {
      _interventions = list;
      _isLoadingInterventions = false;
    });
  }

  Widget _buildPhotoWidget(String photoPath) {
    if (photoPath.isEmpty) {
      return Container(
        height: 220,
        color: const Color(0xFFE2E8F0),
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.image_not_supported_outlined,
                size: 48,
                color: AppConstants.textSecondary,
              ),
              SizedBox(height: 8),
              Text(
                "Pas de photo disponible",
                style: TextStyle(color: AppConstants.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    if (photoPath.startsWith('http')) {
      return Image.network(
        photoPath,
        height: 240,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          height: 200,
          color: const Color(0xFFE2E8F0),
          child: const Center(child: Icon(Icons.broken_image, size: 40)),
        ),
      );
    }

    return LocalPhoto(
      photoPath,
      height: 240,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        height: 200,
        color: const Color(0xFFE2E8F0),
        child: const Center(child: Icon(Icons.broken_image, size: 40)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final isAdmin = authProvider.isAdmin;
    final dateFormat = DateFormat('dd/MM/yyyy à HH:mm');

    return Scaffold(
      backgroundColor: AppConstants.backgroundLight,
      appBar: AppBar(
        title: const Text("Détail du signalement"),
        actions: [
          if (isAdmin)
            IconButton(
              tooltip: "Gérer le signalement",
              icon: const Icon(Icons.edit_note_rounded),
              onPressed: () async {
                final updated = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => ManageReportScreen(report: _currentReport),
                  ),
                );
                if (updated == true && context.mounted) {
                  // Recharger
                  final refreshed = context
                      .read<ReportProvider>()
                      .allReports
                      .firstWhere(
                        (r) => r.id == _currentReport.id,
                        orElse: () => _currentReport,
                      );
                  setState(() {
                    _currentReport = refreshed;
                  });
                  _fetchInterventions();
                }
              },
            ),
        ],
      ),
      bottomNavigationBar: isAdmin
          ? Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: AppConstants.borderSubtle),
                ),
              ),
              child: ElevatedButton.icon(
                onPressed: () async {
                  final updated = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) =>
                          ManageReportScreen(report: _currentReport),
                    ),
                  );
                  if (updated == true && context.mounted) {
                    final refreshed = context
                        .read<ReportProvider>()
                        .allReports
                        .firstWhere(
                          (r) => r.id == _currentReport.id,
                          orElse: () => _currentReport,
                        );
                    setState(() {
                      _currentReport = refreshed;
                    });
                    _fetchInterventions();
                  }
                },
                icon: const Icon(Icons.admin_panel_settings_rounded),
                label: const Text("Gérer ce signalement (Actions Admin)"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.primaryBlue,
                ),
              ),
            )
          : null,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Photo grand format
            _buildPhotoWidget(_currentReport.photo),

            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Badges : Statut + Synchronisation
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      StatusBadge(status: _currentReport.status),
                      SyncBadge(isSynced: _currentReport.isSynced),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Niveau d'obstruction
                  ObstructionBadge(level: _currentReport.obstructionLevel),
                  const SizedBox(height: 16),

                  // Observation
                  const Text(
                    "Observation citoyenne",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.primaryDarkBlue,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: Text(
                        _currentReport.observation.isNotEmpty
                            ? _currentReport.observation
                            : "Aucune observation spécifiée.",
                        style: const TextStyle(fontSize: 14, height: 1.4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Dates et identifiant
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.tag,
                                size: 16,
                                color: AppConstants.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                "Référence : ",
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                _currentReport.id,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppConstants.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 16),
                          Row(
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                size: 16,
                                color: AppConstants.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                "Signalé le : ",
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                dateFormat.format(_currentReport.createdAt),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.update_rounded,
                                size: 16,
                                color: AppConstants.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                "Dernière maj : ",
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                dateFormat.format(_currentReport.updatedAt),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Mini-carte OpenStreetMap centrée
                  const Text(
                    "Localisation géographique",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppConstants.primaryDarkBlue,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      height: 180,
                      child: FlutterMap(
                        options: MapOptions(
                          initialCenter: LatLng(
                            _currentReport.latitude,
                            _currentReport.longitude,
                          ),
                          initialZoom: 15.0,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag
                                .none, // Fixe pour prévisualisation propre
                          ),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                            subdomains: const ['a', 'b', 'c', 'd'],
                            retinaMode: RetinaMode.isHighDensity(context),
                            userAgentPackageName: 'com.example.caniv_alert',
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(
                                  _currentReport.latitude,
                                  _currentReport.longitude,
                                ),
                                width: 40,
                                height: 40,
                                child: const Icon(
                                  Icons.location_on,
                                  size: 40,
                                  color: AppConstants.dangerRed,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "GPS : ${_currentReport.latitude.toStringAsFixed(5)}, ${_currentReport.longitude.toStringAsFixed(5)}",
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Historique des interventions administratives
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Interventions des services",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.primaryDarkBlue,
                        ),
                      ),
                      Text(
                        "${_interventions.length} intervention(s)",
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppConstants.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (_isLoadingInterventions)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_interventions.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppConstants.borderSubtle),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.engineering_outlined,
                            size: 36,
                            color: Color(0xFFCBD5E1),
                          ),
                          SizedBox(height: 6),
                          Text(
                            "Aucune intervention enregistrée pour le moment.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppConstants.textSecondary,
                            ),
                          ),
                        ],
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
                                          Icons.build_rounded,
                                          size: 16,
                                          color: AppConstants.primaryBlue,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          "Intervention municipale",
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      dateFormat.format(item.interventionDate),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppConstants.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  item.comment,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
