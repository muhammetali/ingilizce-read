import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Which version of the app this is: the one in pubspec.yaml.
typedef AppVersion = ({String name, int build});

/// The phone reads it out of the app itself, so it is not asked again by itself when that fails. Whoever cannot do
/// without the answer asks once more: the event log, with the next event.
final appVersionProvider = FutureProvider<AppVersion>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return (name: info.version, build: int.parse(info.buildNumber));
}, retry: (_, _) => null);
