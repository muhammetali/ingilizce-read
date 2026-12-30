import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:litline/core/network/failures.dart';

/// Keeps the token of the staff on this phone.
abstract interface class PreviewToken {
  /// Null when there is none. Throws a [StorageFailure], as [write] does.
  Future<String?> read();
  Future<void> write(String token);
}

/// In the safe place that the system has for such things. It does not leave the phone: on iOS it stays on this device,
/// on Android the backup leaves it out (backup_rules.xml).
class KeychainToken implements PreviewToken {
  const KeychainToken();

  static const _key = 'preview_token';
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device),
  );

  @override
  Future<String?> read() => _try(() => _storage.read(key: _key));

  @override
  Future<void> write(String token) => _try(() => _storage.write(key: _key, value: token));

  /// The error of the system is not passed on: it ends in a log, and nobody can say what it quotes.
  static Future<T> _try<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PlatformException {
      throw const StorageFailure();
    }
  }
}

final previewTokenProvider = Provider<PreviewToken>((ref) => const KeychainToken());
