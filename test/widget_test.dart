import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dineflow/main.dart';

void main() {
  testWidgets('shows splash before login and registration without Firebase', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const DineFlowApp());

    expect(find.text('Sign in'), findsNothing);
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump();

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('New here? Create an account'), findsOneWidget);
    expect(find.text('Connect your Firebase project'), findsNothing);

    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isTrue,
    );
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
      isFalse,
    );

    await tester.tap(find.text('New here? Create an account'));
    await tester.pump();

    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Full name'), findsOneWidget);
    expect(find.byTooltip('Hide password'), findsOneWidget);
  });
}
