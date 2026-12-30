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
  final container = ProviderContainer(
    observers: const [ProviderErrors()],
    overrides: [envProvider.overrideWithValue(Env.ofThisBuild())],
  );
  await prepare(container);
  runApp(UncontrolledProviderScope(container: container, child: const LitlineApp()));
  await widgets.endOfFrame;
  askServer(container);
}
