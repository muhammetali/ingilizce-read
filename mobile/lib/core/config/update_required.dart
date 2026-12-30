import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/core/config/app_version.dart';
import 'package:litline/core/config/remote_config.dart';

/// Whether this version of the app is too old for the server. False as long as either side is not known.
final updateRequiredProvider = Provider<bool>((ref) {
  final version = ref.watch(appVersionProvider).value;
  final oldest = ref.watch(remoteConfigProvider.select((config) => config.minSupportedBuild));
  return version != null && version.build < oldest;
});
