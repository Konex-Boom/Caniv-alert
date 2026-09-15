/// Modèle représentant un signalement de caniveau obstrué
class ReportModel {
  final String id;
  final String userId;
  final String photo; // Chemin local du fichier ou URL distante
  final double latitude;
  final double longitude;
  final String obstructionLevel; // 'low', 'medium', 'high'
  final String observation;
  final String status; // 'pending', 'verified', 'processing', 'resolved', 'rejected'
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isSynced; // Indicateur pour le fonctionnement hors ligne

  ReportModel({
    required this.id,
    required this.userId,
    required this.photo,
    required this.latitude,
    required this.longitude,
    required this.obstructionLevel,
    required this.observation,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.isSynced = false,
  });

  // Conversion vers Map pour SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'photo': photo,
      'latitude': latitude,
      'longitude': longitude,
      'obstruction_level': obstructionLevel,
      'observation': observation,
      'status': status,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'is_synced': isSynced ? 1 : 0,
    };
  }

  // Création depuis Map SQLite
  factory ReportModel.fromMap(Map<String, dynamic> map) {
    return ReportModel(
      id: map['id']?.toString() ?? '',
      userId: map['user_id']?.toString() ?? '',
      photo: map['photo']?.toString() ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      obstructionLevel: map['obstruction_level']?.toString() ?? 'low',
      observation: map['observation']?.toString() ?? '',
      status: map['status']?.toString() ?? 'pending',
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isSynced: (map['is_synced'] == 1 || map['is_synced'] == true),
    );
  }

  // Conversion JSON pour Supabase (sans is_synced qui est propre au client local)
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'photo': photo,
      'latitude': latitude,
      'longitude': longitude,
      'obstruction_level': obstructionLevel,
      'observation': observation,
      'status': status,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  // Création depuis JSON Supabase (un enregistrement venant du serveur est synchronisé)
  factory ReportModel.fromJson(Map<String, dynamic> json) {
    return ReportModel(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      photo: json['photo']?.toString() ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      obstructionLevel: json['obstruction_level']?.toString() ?? 'low',
      observation: json['observation']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isSynced: true,
    );
  }

  ReportModel copyWith({
    String? id,
    String? userId,
    String? photo,
    double? latitude,
    double? longitude,
    String? obstructionLevel,
    String? observation,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isSynced,
  }) {
    return ReportModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      photo: photo ?? this.photo,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      obstructionLevel: obstructionLevel ?? this.obstructionLevel,
      observation: observation ?? this.observation,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
