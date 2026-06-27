import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:resonance/app.dart';

void main() {
  testWidgets('Resonance app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: ResonanceApp()),
    );
    // App renders without throwing
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
