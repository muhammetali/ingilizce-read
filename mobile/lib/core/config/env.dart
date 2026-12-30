import 'package:riverpod/riverpod.dart';

enum AppEnvironment { dev, prod }

/// What this build talks to. The values come from env/*.json through --dart-define-from-file.
class Env {
  const Env({required this.environment, required this.apiBase, required this.contentBase, required this.course});

  /// Fails when a value is missing or makes no sense: there are no defaults that could reach the shops unnoticed.
  factory Env.from(Map<String, String> values) {
    final missing = [
      for (final name in const [_environment, _apiBase, _contentBase, _course])
        if ((values[name] ?? '').isEmpty) name,
    ];
    if (missing.isNotEmpty) {
      throw StateError('${missing.join(', ')} not set. Start the app with `make mobile-run`.');
    }
    return Env(
      environment: AppEnvironment.values.byName(values[_environment]!),
      apiBase: _address(values, _apiBase),
      contentBase: _address(values, _contentBase),
      course: values[_course]!,
    );
  }

  factory Env.ofThisBuild() => Env.from(const {
    _environment: String.fromEnvironment(_environment),
    _apiBase: String.fromEnvironment(_apiBase),
    _contentBase: String.fromEnvironment(_contentBase),
    _course: String.fromEnvironment(_course),
  });

  static const _environment = 'APP_ENV';
  static const _apiBase = 'API_BASE_URL';
  static const _contentBase = 'CONTENT_BASE_URL';
  static const _course = 'COURSE';

  final AppEnvironment environment;
  final Uri apiBase;
  final Uri contentBase;

  /// The code of the course, such as en-tr.
  final String course;

  static Uri _address(Map<String, String> values, String name) {
    final uri = Uri.tryParse(values[name]!);
    if (uri == null || !uri.isScheme('http') && !uri.isScheme('https') || uri.host.isEmpty) {
      throw StateError('$name is not an address: ${values[name]}');
    }
    return uri;
  }
}

/// Set in `main`.
final envProvider = Provider<Env>((ref) => throw UnimplementedError('envProvider is set when the app starts'));
