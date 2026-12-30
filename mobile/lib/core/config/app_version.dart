import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Which version of the app this is: the one in pubspec.yaml.
typedef AppVersion = ({String name, int build});

final appVersionProvider = FutureProvider<AppVersion>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return (name: info.version, build: int.parse(info.buildNumber));
}, retry: (_, _) => null);
