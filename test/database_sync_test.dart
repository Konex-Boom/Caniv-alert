import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:caniv_alert/database/db_helper.dart';
import 'package:caniv_alert/models/report_model.dart';
import 'package:caniv_alert/models/user_model.dart';

void main() {
  late DBHelper helper;
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    helper = await DBHelper.createForTesting(inMemoryDatabasePath);
  });
  tearDown(() async {
    await (await helper.database).close();
  });

  ReportModel report({
    String userId = 'legacy-id',
    String status = 'pending',
    bool synced = false,
    DateTime? updatedAt,
  }) => ReportModel(
    id: 'report-1',
    userId: userId,
    photo: 'data:image/jpeg;base64,AA==',
    latitude: -23,
    longitude: 43,
    obstructionLevel: 'high',
    observation: 'Test',
    status: status,
    createdAt: DateTime.utc(2026),
    updatedAt: updatedAt ?? DateTime.utc(2026),
    isSynced: synced,
  );

  test('remote pull preserves an unsent admin status', () async {
    await helper.insertReport(report(status: 'resolved'));
    await helper.mergeRemoteReport(report(status: 'pending', synced: true));
    final saved = await helper.getReportById('report-1');
    expect(saved!.status, 'resolved');
    expect(saved.isSynced, false);
  });

  test('remote pull refreshes an acknowledged report', () async {
    await helper.insertReport(report(synced: true));
    await helper.mergeRemoteReport(report(status: 'resolved', synced: true));
    expect((await helper.getReportById('report-1'))!.status, 'resolved');
  });

  test('acknowledgement never marks a newer local edit as sent', () async {
    final sent = report();
    await helper.insertReport(sent);
    await helper.updateReportStatus(sent.id, 'processing');
    await helper.acknowledgeReport(
      sent,
      photoUrl: 'https://example.test/photo.jpg',
    );
    final saved = await helper.getReportById(sent.id);
    expect(saved!.isSynced, false);
    expect(saved.status, 'processing');
    expect(saved.photo, sent.photo);
  });

  test('successful upload persists its shared photo URL', () async {
    final sent = report();
    await helper.insertReport(sent);
    await helper.acknowledgeReport(
      sent,
      photoUrl: 'https://example.test/photo.jpg',
    );
    final saved = await helper.getReportById(sent.id);
    expect(saved!.isSynced, true);
    expect(saved.photo, 'https://example.test/photo.jpg');
  });

  test(
    'verified remote identity migrates legacy reports without deleting them',
    () async {
      await helper.insertUser(
        UserModel(
          id: 'legacy-id',
          name: 'Daniel',
          email: 'test@example.test',
          role: 'citizen',
          createdAt: DateTime.utc(2026),
        ),
      );
      await helper.insertReport(report(synced: true));
      await helper.cacheAuthenticatedUser(
        UserModel(
          id: 'remote-uuid',
          name: 'Daniel',
          email: 'test@example.test',
          role: 'citizen',
          createdAt: DateTime.utc(2026),
        ),
      );
      final saved = await helper.getReportById('report-1');
      expect(saved!.userId, 'remote-uuid');
      expect(saved.isSynced, false);
      expect(await helper.getUserById('legacy-id'), isNull);
      expect((await helper.getUserById('remote-uuid'))!.role, 'citizen');
    },
  );

  test(
    'version 1 migration erases plaintext credentials and preserves reports',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'caniv-migration-',
      );
      final path = '${directory.path}/legacy.db';
      try {
        final legacy = await openDatabase(
          path,
          version: 1,
          onCreate: (db, _) async {
            await db.execute(
              'CREATE TABLE users (id TEXT PRIMARY KEY, name TEXT, email TEXT, password TEXT, role TEXT, created_at TEXT)',
            );
            await db.execute('CREATE TABLE reports (id TEXT PRIMARY KEY)');
            await db.insert('users', {
              'id': 'old',
              'password': 'legacy-password',
            });
            await db.insert('reports', {'id': 'preserved'});
          },
        );
        await legacy.close();
        final upgraded = await DBHelper.createForTesting(path);
        final db = await upgraded.database;
        expect((await db.query('users')).single['password'], isNull);
        expect((await db.query('reports')).single['id'], 'preserved');
        await db.close();
      } finally {
        await directory.delete(recursive: true);
      }
    },
  );
}
