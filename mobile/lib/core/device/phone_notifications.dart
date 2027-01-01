import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as zones;

/// What the phone shows of the app while the app is closed.
abstract interface class PhoneNotifications {
  /// Whether the reader lets the app show anything.
  Future<bool> areAllowed();

  /// Lets the phone ask the reader. It does so only once or twice in the life of an app; later it says nothing.
  Future<void> ask();

  /// From now on [text] is shown at [times] and at no other time. The reader finds it in the settings of the phone
  /// under [name].
  Future<void> showAt(List<DateTime> times, {required String text, required String name});
}

final phoneNotificationsProvider = Provider<PhoneNotifications>((ref) => LocalNotifications());

/// Nothing comes from a server: the phone itself knows when.
class LocalNotifications implements PhoneNotifications {
  static const _channel = 'reminder';

  /// Drawn by tools/brand/make.sh.
  static const _icon = 'ic_notification';

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _isReady;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin.resolvePlatformSpecificImplementation();
  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin.resolvePlatformSpecificImplementation();

  /// Once for all who ask, also at the same time. A phone that could not be made ready is asked again the next time:
  /// what went wrong once is not kept for the life of the app.
  Future<void> _prepare() => _isReady ??= _start();

  /// Asks for nothing yet, and shows nothing to whoever is in the app.
  Future<void> _start() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_icon),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
            defaultPresentAlert: false,
            defaultPresentBanner: false,
            defaultPresentList: false,
            defaultPresentSound: false,
            defaultPresentBadge: false,
          ),
        ),
      );
    } on Object {
      _isReady = null;
      rethrow;
    }
  }

  @override
  Future<bool> areAllowed() async {
    await _prepare();
    return await _android?.areNotificationsEnabled() ?? (await _ios?.checkPermissions())?.isEnabled ?? false;
  }

  @override
  Future<void> ask() async {
    await _prepare();
    await _android?.requestNotificationsPermission();
    await _ios?.requestPermissions(alert: true, sound: true);
  }

  @override
  Future<void> showAt(List<DateTime> times, {required String text, required String name}) async {
    await _prepare();
    await _plugin.cancelAll();
    for (final (id, time) in times.indexed) {
      await _plugin.zonedSchedule(
        id: id,
        title: text,
        // A moment is the same in every zone; which one the phone is in does not matter here.
        scheduledDate: zones.TZDateTime.from(time, zones.UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(_channel, name),
          iOS: const DarwinNotificationDetails(),
        ),
        // Android may take up to an hour longer. To be punctual, the app would need the permission of an alarm clock.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
