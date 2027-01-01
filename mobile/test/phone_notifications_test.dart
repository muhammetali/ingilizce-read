import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/core/device/phone_notifications.dart';

/// The phone of these tests is an Android one that answers what the tests say.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test('a phone that could not be made ready is asked again the next time, and a ready one is not', () async {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final asked = <String>[];
    var isBroken = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      if (call.method == 'initialize' && isBroken) throw PlatformException(code: 'not now');
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final phone = LocalNotifications();

    await expectLater(phone.areAllowed(), throwsA(isA<PlatformException>()));
    isBroken = false;
    expect(await phone.areAllowed(), isTrue);
    expect(asked, ['initialize', 'initialize', 'areNotificationsEnabled']);

    expect(await phone.areAllowed(), isTrue);
    expect(asked.where((method) => method == 'initialize'), hasLength(2));
  });

  test('those who ask at the same time make the phone ready once', () async {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final asked = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final phone = LocalNotifications();
    await (phone.areAllowed(), phone.areAllowed()).wait;
    expect(asked.where((method) => method == 'initialize'), hasLength(1));
  });
}
