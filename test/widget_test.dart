import 'package:flutter_test/flutter_test.dart';
import 'package:caniv_alert/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const CanivAlertApp());
  });
}
