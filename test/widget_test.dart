import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:caniv_alert/widgets/local_photo.dart';
import 'package:caniv_alert/widgets/status_badge.dart';

void main() {
  testWidgets('a malformed cached photo has a visible fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: LocalPhoto('data:image/jpeg;base64,%%%')),
    );
    expect(find.byIcon(Icons.broken_image), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('a resolved report displays its status', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: StatusBadge(status: 'resolved')),
      ),
    );
    expect(find.text('Résolu'), findsOneWidget);
  });
}
