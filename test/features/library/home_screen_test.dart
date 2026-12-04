import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scanpro/features/library/presentation/home_screen.dart';

void main() {
  testWidgets('home shows the primary scan action and empty state', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: HomeScreen())),
    );
    await tester.pump();

    expect(find.text('ScanPro'), findsOneWidget);
    expect(find.text('Scan your first document'), findsOneWidget);
    expect(find.text('Scan'), findsOneWidget);
  });
}
