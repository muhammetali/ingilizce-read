import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/app/app.dart';
import 'package:litline/app/errors.dart';
import 'package:litline/core/config/env.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  logUncaughtErrors();
  runApp(
    ProviderScope(
      observers: const [ProviderErrors()],
      overrides: [envProvider.overrideWithValue(Env.ofThisBuild())],
      child: const LitlineApp(),
    ),
  );
}
