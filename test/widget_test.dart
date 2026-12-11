import 'package:flutter_test/flutter_test.dart';

import 'package:dineflow/main.dart';

void main() {
  testWidgets('opens directly to login and registration before configuration', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const DineFlowApp());

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('New here? Create an account'), findsOneWidget);
    expect(find.text('Connect your Firebase project'), findsNothing);

    await tester.tap(find.text('New here? Create an account'));
    await tester.pump();

    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Full name'), findsOneWidget);
  });
}
