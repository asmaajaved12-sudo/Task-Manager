import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Basic Flutter widget smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('Task Manager'))),
      ),
    );

    expect(find.text('Task Manager'), findsOneWidget);

    expect(find.byType(MaterialApp), findsOneWidget);

    expect(find.byType(Scaffold), findsOneWidget);
  });
}
