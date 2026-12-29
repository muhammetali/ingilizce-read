import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:litline/app/app.dart';
import 'package:litline/core/config/env.dart';
import 'package:litline/core/database/database.dart';
import 'package:material_ui/material_ui.dart';

/// Runs on a phone or simulator: the app starts with its values, its tabs work and its database opens.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the app starts', (tester) async {
    final container = ProviderContainer(overrides: [envProvider.overrideWithValue(Env.ofThisBuild())]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const LitlineApp()));
    await tester.pumpAndSettle();
    for (final name in ['Tekrar', 'İlerleme', 'Kütüphane']) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));
      await tester.pumpAndSettle();
      expect(find.text(name), findsNWidgets(2));
    }
    expect(container.read(envProvider).course, 'en-tr');
    final database = container.read(databaseProvider);
    expect(await database.select(database.events).get(), isEmpty);
  });
}
