import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/user_model.dart';
import '../models/report_model.dart';
import '../models/intervention_model.dart';

/// Gestionnaire de la base de données locale SQLite pour le fonctionnement hors ligne
class DBHelper {
  static const String _dbName = 'caniv_alert.db';
  static const int _dbVersion = 1;

  // Tables
  static const String tableUsers = 'users';
  static const String tableReports = 'reports';
  static const String tableInterventions = 'interventions';

  // Singleton
  DBHelper._internal();
  static final DBHelper instance = DBHelper._internal();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Table Utilisateurs
    await db.execute('''
      CREATE TABLE $tableUsers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        email TEXT UNIQUE NOT NULL,
        password TEXT,
        role TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    // 2. Table Signalements (avec indicateur is_synced pour le hors-ligne)
    await db.execute('''
      CREATE TABLE $tableReports (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        photo TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        obstruction_level TEXT NOT NULL,
        observation TEXT,
        status TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (user_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');

    // 3. Table Interventions
    await db.execute('''
      CREATE TABLE $tableInterventions (
        id TEXT PRIMARY KEY,
        report_id TEXT NOT NULL,
        admin_id TEXT NOT NULL,
        comment TEXT NOT NULL,
        intervention_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (report_id) REFERENCES $tableReports (id) ON DELETE CASCADE,
        FOREIGN KEY (admin_id) REFERENCES $tableUsers (id) ON DELETE CASCADE
      )
    ''');
  }

  /// Vide entièrement la base locale (utilisateurs, signalements, interventions).
  /// Utilisé par le bouton "Effacer les données locales".
  Future<void> deleteAllLocalData() async {
    final db = await database;
    await db.delete(tableInterventions);
    await db.delete(tableReports);
    await db.delete(tableUsers);
  }

  /// Insère le compte administrateur par défaut (récupération d'accès après effacement).
  Future<void> insertDefaultAdmin() async {
    final now = DateTime.now();
    await insertUser(
      UserModel(
        id: 'admin_default',
        name: 'Administrateur canivalert',
        email: 'konexdrack601@gmail.com',
        password: 'admin123',
        role: 'admin',
        createdAt: now,
      ),
    );
  }

  // ==========================================
  // GESTION DES UTILISATEURS
  // ==========================================

  Future<int> insertUser(UserModel user) async {
    final db = await database;
    return await db.insert(
      tableUsers,
      user.toMap(includePassword: true),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<UserModel?> getUserByEmail(String email) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableUsers,
      where: 'LOWER(email) = ?',
      whereArgs: [email.toLowerCase().trim()],
      limit: 1,
    );
    if (maps.isNotEmpty) {
      return UserModel.fromMap(maps.first);
    }
    return null;
  }

  Future<UserModel?> getUserById(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableUsers,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isNotEmpty) {
      return UserModel.fromMap(maps.first);
    }
    return null;
  }

  // ==========================================
  // GESTION DES SIGNALEMENTS
  // ==========================================

  Future<int> insertReport(ReportModel report) async {
    final db = await database;
    return await db.insert(
      tableReports,
      report.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ReportModel>> getAllReports() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableReports,
      orderBy: 'created_at DESC',
    );
    return maps.map((map) => ReportModel.fromMap(map)).toList();
  }

  Future<List<ReportModel>> getReportsByUserId(String userId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableReports,
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return maps.map((map) => ReportModel.fromMap(map)).toList();
  }

  Future<ReportModel?> getReportById(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableReports,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isNotEmpty) {
      return ReportModel.fromMap(maps.first);
    }
    return null;
  }

  Future<int> updateReport(ReportModel report) async {
    final db = await database;
    return await db.update(
      tableReports,
      report.toMap(),
      where: 'id = ?',
      whereArgs: [report.id],
    );
  }

  Future<int> updateReportStatus(String reportId, String status) async {
    final db = await database;
    return await db.update(
      tableReports,
      {
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
        'is_synced': 0, // Doit être resynchronisé vers Supabase
      },
      where: 'id = ?',
      whereArgs: [reportId],
    );
  }

  Future<int> markReportAsSynced(String id) async {
    final db = await database;
    return await db.update(
      tableReports,
      {'is_synced': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<ReportModel>> getUnsyncedReports() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableReports,
      where: 'is_synced = ?',
      whereArgs: [0],
    );
    return maps.map((map) => ReportModel.fromMap(map)).toList();
  }

  // ==========================================
  // GESTION DES INTERVENTIONS
  // ==========================================

  Future<int> insertIntervention(InterventionModel intervention) async {
    final db = await database;
    return await db.insert(
      tableInterventions,
      intervention.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<InterventionModel>> getInterventionsByReportId(String reportId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableInterventions,
      where: 'report_id = ?',
      whereArgs: [reportId],
      orderBy: 'intervention_date DESC',
    );
    return maps.map((map) => InterventionModel.fromMap(map)).toList();
  }

  Future<List<InterventionModel>> getUnsyncedInterventions() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableInterventions,
      where: 'is_synced = ?',
      whereArgs: [0],
    );
    return maps.map((map) => InterventionModel.fromMap(map)).toList();
  }

  Future<int> markInterventionAsSynced(String id) async {
    final db = await database;
    return await db.update(
      tableInterventions,
      {'is_synced': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ==========================================
  // STATISTIQUES POUR LE DASHBOARD ADMIN
  // ==========================================

  Future<Map<String, int>> getReportStats() async {
    final db = await database;
    final results = await db.rawQuery('''
      SELECT status, COUNT(*) as count 
      FROM $tableReports 
      GROUP BY status
    ''');

    final stats = {
      'total': 0,
      'pending': 0,
      'verified': 0,
      'processing': 0,
      'resolved': 0,
      'rejected': 0,
    };

    int total = 0;
    for (var row in results) {
      final status = row['status'] as String? ?? '';
      final count = (row['count'] as num?)?.toInt() ?? 0;
      if (stats.containsKey(status)) {
        stats[status] = count;
      }
      total += count;
    }
    stats['total'] = total;
    return stats;
  }
}
