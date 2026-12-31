import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/app/app.dart';
import 'package:litline/app/errors.dart';
import 'package:litline/app/start.dart';
import 'package:litline/core/config/env.dart';

Future<void> main() async {
  final widgets = WidgetsFlutterBinding.ensureInitialized();
  logUncaughtErrors();
  registerFontLicenses();
  final env = Env.ofThisBuild();
  final container = containerFrom(
    (overrides) => ProviderContainer(
      observers: const [ProviderErrors()],
      overrides: [envProvider.overrideWithValue(env), ...overrides],
    ),
  );
  await prepare(container);
  runApp(UncontrolledProviderScope(container: container, child: const AppRoot()));
  await widgets.endOfFrame;
  askServer(container);
  keepReminding(container);
  watchForAds(container);
}
