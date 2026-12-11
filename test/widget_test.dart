import 'package:flutter_test/flutter_test.dart';

import 'package:dineflow/main.dart';

void main() {
  testWidgets('shows Firebase setup instructions before configuration', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const DineFlowApp());

    expect(find.text('Connect your Firebase project'), findsOneWidget);
    expect(find.textContaining('--dart-define'), findsOneWidget);
  });
}
