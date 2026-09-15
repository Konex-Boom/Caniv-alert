/// Modèle représentant une intervention administrative sur un signalement
class InterventionModel {
  final String id;
  final String reportId;
  final String adminId;
  final String comment;
  final DateTime interventionDate;
  final DateTime createdAt;
  final bool isSynced;

  InterventionModel({
    required this.id,
    required this.reportId,
    required this.adminId,
    required this.comment,
    required this.interventionDate,
    required this.createdAt,
    this.isSynced = false,
  });

  // Conversion vers Map pour SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'report_id': reportId,
      'admin_id': adminId,
      'comment': comment,
      'intervention_date': interventionDate.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'is_synced': isSynced ? 1 : 0,
    };
  }

  // Création depuis Map SQLite
  factory InterventionModel.fromMap(Map<String, dynamic> map) {
    return InterventionModel(
      id: map['id']?.toString() ?? '',
      reportId: map['report_id']?.toString() ?? '',
      adminId: map['admin_id']?.toString() ?? '',
      comment: map['comment']?.toString() ?? '',
      interventionDate: map['intervention_date'] != null
          ? DateTime.tryParse(map['intervention_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isSynced: (map['is_synced'] == 1 || map['is_synced'] == true),
    );
  }

  // Conversion JSON pour Supabase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'report_id': reportId,
      'admin_id': adminId,
      'comment': comment,
      'intervention_date': interventionDate.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  // Création depuis JSON Supabase
  factory InterventionModel.fromJson(Map<String, dynamic> json) {
    return InterventionModel(
      id: json['id']?.toString() ?? '',
      reportId: json['report_id']?.toString() ?? '',
      adminId: json['admin_id']?.toString() ?? '',
      comment: json['comment']?.toString() ?? '',
      interventionDate: json['intervention_date'] != null
          ? DateTime.tryParse(json['intervention_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isSynced: true,
    );
  }

  InterventionModel copyWith({
    String? id,
    String? reportId,
    String? adminId,
    String? comment,
    DateTime? interventionDate,
    DateTime? createdAt,
    bool? isSynced,
  }) {
    return InterventionModel(
      id: id ?? this.id,
      reportId: reportId ?? this.reportId,
      adminId: adminId ?? this.adminId,
      comment: comment ?? this.comment,
      interventionDate: interventionDate ?? this.interventionDate,
      createdAt: createdAt ?? this.createdAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
