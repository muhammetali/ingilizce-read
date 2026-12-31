import 'package:riverpod/riverpod.dart';

enum AppEnvironment { dev, prod }

/// The names of the app's places for ads, as the ad network knows them on one kind of phone.
typedef AdUnits = ({String card, String interstitial});

/// What this build talks to. The values come from env/*.json through --dart-define-from-file.
class Env {
  const Env({
    required this.environment,
    required this.apiBase,
    required this.contentBase,
    required this.siteBase,
    required this.course,
    required this.androidAds,
    required this.iosAds,
  });

  /// Fails when a value is missing or makes no sense: there are no defaults that could reach the shops unnoticed.
  factory Env.from(Map<String, String> values) {
    final missing = [
      for (final name in _names)
        if ((values[name] ?? '').isEmpty) name,
    ];
    if (missing.isNotEmpty) {
      throw StateError('${missing.join(', ')} not set. Start the app with `make mobile-run`.');
    }
    return Env(
      environment: AppEnvironment.values.byName(values[_environment]!),
      apiBase: _address(values, _apiBase),
      contentBase: _address(values, _contentBase),
      siteBase: _address(values, _siteBase),
      course: values[_course]!,
      androidAds: (card: values[_androidCard]!, interstitial: values[_androidInterstitial]!),
      iosAds: (card: values[_iosCard]!, interstitial: values[_iosInterstitial]!),
    );
  }

  factory Env.ofThisBuild() => Env.from(const {
    _environment: String.fromEnvironment(_environment),
    _apiBase: String.fromEnvironment(_apiBase),
    _contentBase: String.fromEnvironment(_contentBase),
    _siteBase: String.fromEnvironment(_siteBase),
    _course: String.fromEnvironment(_course),
    _androidAppId: String.fromEnvironment(_androidAppId),
    _iosAppId: String.fromEnvironment(_iosAppId),
    _androidCard: String.fromEnvironment(_androidCard),
    _androidInterstitial: String.fromEnvironment(_androidInterstitial),
    _iosCard: String.fromEnvironment(_iosCard),
    _iosInterstitial: String.fromEnvironment(_iosInterstitial),
  });

  static const _environment = 'APP_ENV';
  static const _apiBase = 'API_BASE_URL';
  static const _contentBase = 'CONTENT_BASE_URL';
  static const _siteBase = 'SITE_BASE_URL';
  static const _course = 'COURSE';

  // Read by build.gradle.kts and by the script in the Xcode project. Without them the app would not even start.
  static const _androidAppId = 'ADS_APP_ID_ANDROID';
  static const _iosAppId = 'ADS_APP_ID_IOS';

  static const _androidCard = 'ADS_CARD_ANDROID';
  static const _androidInterstitial = 'ADS_INTERSTITIAL_ANDROID';
  static const _iosCard = 'ADS_CARD_IOS';
  static const _iosInterstitial = 'ADS_INTERSTITIAL_IOS';
  static const _names = [
    _environment,
    _apiBase,
    _contentBase,
    _siteBase,
    _course,
    _androidAppId,
    _iosAppId,
    _androidCard,
    _androidInterstitial,
    _iosCard,
    _iosInterstitial,
  ];

  final AppEnvironment environment;
  final Uri apiBase;
  final Uri contentBase;

  /// The pages for the browser, such as the privacy policy.
  final Uri siteBase;

  /// The code of the course, such as en-tr.
  final String course;
  final AdUnits androidAds;
  final AdUnits iosAds;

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
