import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/user_model.dart';
import '../models/report_model.dart';
import '../models/intervention_model.dart';

/// Gestionnaire de la base de données locale SQLite pour le fonctionnement hors ligne
class DBHelper {
  static const String _dbName = 'caniv_alert.db';
  static const int _dbVersion = 2;

  // Tables
  static const String tableUsers = 'users';
  static const String tableReports = 'reports';
  static const String tableInterventions = 'interventions';

  // Singleton
  DBHelper._internal();
  static final DBHelper instance = DBHelper._internal();

  Database? _database;

  /// Creates an isolated database with the production schema and migrations.
  static Future<DBHelper> createForTesting(String path) async {
    final helper = DBHelper._internal();
    helper._database = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: helper._onCreate,
      onUpgrade: helper._onUpgrade,
    );
    return helper;
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) await db.update(tableUsers, {'password': null});
  }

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
      onUpgrade: _onUpgrade,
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

  /// Migrate legacy local IDs only after successful remote authentication.
  Future<void> cacheAuthenticatedUser(UserModel user) async {
    final db = await database;
    await db.transaction((txn) async {
      final previous = await txn.query(
        tableUsers,
        where: 'LOWER(email) = ?',
        whereArgs: [user.email.toLowerCase()],
      );
      for (final row in previous) {
        final oldId = row['id'] as String;
        if (oldId != user.id) {
          await txn.update(
            tableReports,
            {'user_id': user.id, 'is_synced': 0},
            where: 'user_id = ?',
            whereArgs: [oldId],
          );
          await txn.update(
            tableInterventions,
            {'admin_id': user.id, 'is_synced': 0},
            where: 'admin_id = ?',
            whereArgs: [oldId],
          );
          await txn.delete(tableUsers, where: 'id = ?', whereArgs: [oldId]);
        }
      }
      await txn.insert(tableUsers, {
        ...user.toMap(),
        'password': null,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  /// Pulls must never overwrite pending local edits.
  Future<void> mergeRemoteReport(ReportModel remote) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        tableReports,
        where: 'id = ?',
        whereArgs: [remote.id],
      );
      if (rows.isNotEmpty && rows.first['is_synced'] == 0) return;
      await txn.insert(
        tableReports,
        remote.copyWith(isSynced: true).toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  /// Acknowledge only the exact version sent; concurrent edits remain queued.
  Future<void> acknowledgeReport(ReportModel sent, {String? photoUrl}) async {
    final db = await database;
    await db.update(
      tableReports,
      {'is_synced': 1, if (photoUrl != null) 'photo': photoUrl},
      where: 'id = ? AND updated_at = ? AND status = ? AND user_id = ?',
      whereArgs: [
        sent.id,
        sent.updatedAt.toIso8601String(),
        sent.status,
        sent.userId,
      ],
    );
  }

  // ==========================================
  // GESTION DES UTILISATEURS
  // ==========================================

  Future<int> insertUser(UserModel user) async {
    final db = await database;
    return await db.insert(tableUsers, {
      ...user.toMap(),
      'password': null,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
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

  Future<List<InterventionModel>> getInterventionsByReportId(
    String reportId,
  ) async {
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
