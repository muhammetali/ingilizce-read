import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Which version of the app this is: the one in pubspec.yaml.
typedef AppVersion = ({String name, int build});

/// Read once for each start, and not again when that fails: the phone reads it out of the app itself, so a second
/// question gets the answer of the first, and the plugin keeps an answer by itself.
final appVersionProvider = FutureProvider<AppVersion>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return (name: info.version, build: int.parse(info.buildNumber));
}, retry: (_, _) => null);
