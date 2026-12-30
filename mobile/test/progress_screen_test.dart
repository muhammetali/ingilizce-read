import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fake_content.dart';
import 'support/screens.dart';

/// The progress, as far as it is.
void main() {
  Future<ProviderContainer> openProgress(WidgetTester tester, {List<ProgressEvent> before = const []}) async {
    final container = await openApp(tester, FakeContent()..publish(catalog()));
    await container.read(eventLogProvider).appendAll(before);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('İlerleme')));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('the progress shows the goal of the day, which can be changed there', (tester) async {
    await openProgress(tester, before: const [ActiveTime(seconds: 200, screen: ActiveScreen.reader)]);
    expect(find.text('Bugün 3 / 10 dakika'), findsOneWidget);
    await tester.tap(find.text('Bugün 3 / 10 dakika'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SelectBox, '5 dakika'));
    await tester.pumpAndSettle();
    expect(find.text('Bugün 3 / 5 dakika'), findsOneWidget);
  });

  group('good screens:', () {
    testOnPhones('the progress', (tester) async {
      final container = await openProgress(tester);
      await expectGoodScreen(tester, container, 'progress');
    });
  });
}
