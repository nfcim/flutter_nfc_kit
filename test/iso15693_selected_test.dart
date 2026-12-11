import 'package:flutter/services.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tests for `iso15693Select`. It only forwards the encoded request flags to the
/// native method channel, so the tests assert the channel call the plugin makes;
/// the native framing is covered by the iOS integration.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_nfc_kit/method');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'iso15693Select':
          return null;
        default:
          fail('Unexpected method: ${call.method}');
      }
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('iso15693Select defaults to the high data rate flag', () async {
    await FlutterNfcKit.iso15693Select();
    final call = calls.single;
    expect(call.method, 'iso15693Select');
    // highDataRate == 0x02.
    expect((call.arguments as Map)['iso15693Flags'], 0x02);
  });

  test('iso15693Select forwards explicit request flags', () async {
    await FlutterNfcKit.iso15693Select(
      iso15693Flags: Iso15693RequestFlags(
        highDataRate: true,
        dualSubCarriers: true,
      ),
    );
    // dualSubCarriers 0x01 | highDataRate 0x02 == 0x03.
    expect((calls.single.arguments as Map)['iso15693Flags'], 0x03);
  });
}
