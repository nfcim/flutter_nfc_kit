/*
 * Copyright (C) 2026 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ndef/ndef.dart' as ndef;

const Timeout _sessionTimeout = Timeout(Duration(minutes: 2));

/// Error every tag operation is rejected with while no polling session holds a tag.
final Matcher _noTagPolled = isA<PlatformException>()
    .having((PlatformException e) => e.code, 'code', '406')
    .having((PlatformException e) => e.message, 'message', 'No tag polled');

/// Error [FlutterNfcKit.finish] rejects native calls with when they are still pending.
final Matcher _cancelledByFinish = isA<PlatformException>()
    .having((PlatformException e) => e.code, 'code', '503')
    .having((PlatformException e) => e.message, 'message',
        'Session transitioned to cleanup state');

/// Error of a [FlutterNfcKit.poll] that ends without any tag entering the reader field.
final Matcher _pollTimeout = isA<PlatformException>()
    .having((PlatformException e) => e.code, 'code', '408')
    .having((PlatformException e) => e.message, 'message',
        'Polling tag timeout');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('flutter_nfc_kit-models', () {
    testWidgets('MifareInfo constructor', (WidgetTester tester) async {
      final MifareInfo info =
          MifareInfo('mifare_classic', 4096, 16, 64, 16);
      expect(info.type, 'mifare_classic');
      expect(info.size, 4096);
      expect(info.blockSize, 16);
      expect(info.blockCount, 64);
      expect(info.sectorCount, 16);
    });

    testWidgets('MifareInfo.fromJson', (WidgetTester tester) async {
      final MifareInfo info = MifareInfo.fromJson(<String, dynamic>{
        'type': 'mifare_ultralight',
        'size': 137,
        'blockSize': 4,
        'blockCount': 36,
        'sectorCount': null,
      });
      expect(info.type, 'mifare_ultralight');
      expect(info.size, 137);
      expect(info.blockSize, 4);
      expect(info.blockCount, 36);
      expect(info.sectorCount, isNull);
    });

    testWidgets('MifareInfo.toJson', (WidgetTester tester) async {
      final Map<String, dynamic> json =
          MifareInfo('mifare_classic', 4096, 16, 64, 16).toJson();
      expect(json['type'], 'mifare_classic');
      expect(json['size'], 4096);
      expect(json['blockSize'], 16);
      expect(json['blockCount'], 64);
      expect(json['sectorCount'], 16);
    });

    testWidgets('NFCTag constructor', (WidgetTester tester) async {
      final NFCTag tag = NFCTag(
        NFCTagType.mifare_ultralight,
        '04AABBCC',
        'ISO 14443-3 (Type A)',
        '0044',
        '00',
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        true,
        'nfcforum.type2',
        137,
        true,
        true,
        null,
        MifareInfo('mifare_ultralight', 137, 4, 36, null),
      );
      expect(tag.type, NFCTagType.mifare_ultralight);
      expect(tag.id, '04AABBCC');
      expect(tag.standard, 'ISO 14443-3 (Type A)');
      expect(tag.atqa, '0044');
      expect(tag.sak, '00');
      expect(tag.ndefAvailable, isTrue);
      expect(tag.ndefType, 'nfcforum.type2');
      expect(tag.ndefCapacity, 137);
      expect(tag.ndefWritable, isTrue);
      expect(tag.mifareInfo?.blockCount, 36);
    });

    testWidgets('NFCTag.fromJson', (WidgetTester tester) async {
      final NFCTag tag = NFCTag.fromJson(<String, dynamic>{
        'type': 'iso7816',
        'id': '04CCDD',
        'standard': 'ISO 14443-4 (Type A)',
        'historicalBytes': '80',
        'ndefAvailable': false,
      });
      expect(tag.type, NFCTagType.iso7816);
      expect(tag.id, '04CCDD');
      expect(tag.standard, 'ISO 14443-4 (Type A)');
      expect(tag.historicalBytes, '80');
      expect(tag.ndefAvailable, isFalse);
    });

    testWidgets('NFCTag.toJson', (WidgetTester tester) async {
      final NFCTag tag = NFCTag(
        NFCTagType.iso15693,
        'E004',
        'ISO 15693',
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        null,
        '12',
        null,
        null,
        null,
        null,
        null,
        null,
        null,
      );
      final Map<String, dynamic> json = tag.toJson();
      final NFCTag back = NFCTag.fromJson(jsonDecode(jsonEncode(json)));
      expect(back.type, NFCTagType.iso15693);
      expect(back.id, 'E004');
      expect(back.standard, 'ISO 15693');
      expect(back.dsfId, '12');
      expect(back.toJson(), json);
    });

    testWidgets('NDEFRawRecord constructor', (WidgetTester tester) async {
      final NDEFRawRecord raw = NDEFRawRecord(
          '01', '0268', '54', ndef.TypeNameFormat.nfcWellKnown);
      expect(raw.identifier, '01');
      expect(raw.payload, '0268');
      expect(raw.type, '54');
      expect(raw.typeNameFormat, ndef.TypeNameFormat.nfcWellKnown);
    });

    testWidgets('NDEFRawRecord.fromJson', (WidgetTester tester) async {
      final NDEFRawRecord raw = NDEFRawRecord.fromJson(<String, dynamic>{
        'identifier': '',
        'payload': '02656E4869',
        'type': '54',
        'typeNameFormat': 'nfcWellKnown',
      });
      expect(raw.identifier, '');
      expect(raw.payload, '02656E4869');
      expect(raw.type, '54');
      expect(raw.typeNameFormat, ndef.TypeNameFormat.nfcWellKnown);
    });

    testWidgets('NDEFRawRecord.toJson', (WidgetTester tester) async {
      final Map<String, dynamic> json = NDEFRawRecord(
        '',
        '02656E4869',
        '54',
        ndef.TypeNameFormat.nfcWellKnown,
      ).toJson();
      expect(json['identifier'], '');
      expect(json['payload'], '02656E4869');
      expect(json['type'], '54');
      expect(json['typeNameFormat'], 'nfcWellKnown');
    });

    testWidgets('Iso15693RequestFlags constructor', (WidgetTester tester) async {
      final Iso15693RequestFlags flags = Iso15693RequestFlags(
        dualSubCarriers: true,
        highDataRate: true,
      );
      expect(flags.dualSubCarriers, isTrue);
      expect(flags.highDataRate, isTrue);
      expect(flags.inventory, isFalse);
      expect(flags.protocolExtension, isFalse);
      expect(flags.select, isFalse);
      expect(flags.address, isFalse);
      expect(flags.option, isFalse);
      expect(flags.commandSpecificBit8, isFalse);
    });

    testWidgets('Iso15693RequestFlags.encode', (WidgetTester tester) async {
      expect(Iso15693RequestFlags().encode(), 0x00);
      expect(
        Iso15693RequestFlags(
          dualSubCarriers: true,
          highDataRate: true,
          address: true,
          option: true,
        ).encode(),
        0x63,
      );
      final Iso15693RequestFlags all = Iso15693RequestFlags(
        dualSubCarriers: true,
        highDataRate: true,
        inventory: true,
        protocolExtension: true,
        select: true,
        address: true,
        option: true,
        commandSpecificBit8: true,
      );
      expect(all.encode(), 0xFF);
    });

    testWidgets('Iso15693RequestFlags.fromRaw', (WidgetTester tester) async {
      final Iso15693RequestFlags flags =
          Iso15693RequestFlags.fromRaw(0xA5);
      expect(flags.dualSubCarriers, isTrue);
      expect(flags.highDataRate, isFalse);
      expect(flags.inventory, isTrue);
      expect(flags.protocolExtension, isFalse);
      expect(flags.select, isFalse);
      expect(flags.address, isTrue);
      expect(flags.option, isFalse);
      expect(flags.commandSpecificBit8, isTrue);
      // round-trip on every single-bit value
      for (int r = 0; r <= 0xFF; r++) {
        expect(Iso15693RequestFlags.fromRaw(r).encode(), r);
      }
    });

    testWidgets('NDEFRecordConvert.toRaw', (WidgetTester tester) async {
      final ndef.TextRecord record =
          ndef.TextRecord(language: 'en', text: 'Hi');
      final NDEFRawRecord raw = record.toRaw();
      expect(raw.typeNameFormat, ndef.TypeNameFormat.nfcWellKnown);
      expect(raw.type, '54');
      expect(raw.identifier, '');
      expect(raw.payload, '02656e4869');
    });

    testWidgets('NDEFRecordConvert.fromRaw', (WidgetTester tester) async {
      final NDEFRawRecord raw = NDEFRawRecord(
        '',
        '02656e4869',
        '54',
        ndef.TypeNameFormat.nfcWellKnown,
      );
      final ndef.NDEFRecord record = NDEFRecordConvert.fromRaw(raw);
      expect(record, isA<ndef.TextRecord>());
      final ndef.TextRecord text = record as ndef.TextRecord;
      expect(text.language, 'en');
      expect(text.text, 'Hi');
      // full round-trip back to raw
      final NDEFRawRecord back = text.toRaw();
      expect(back.payload, raw.payload);
      expect(back.type, raw.type);
      expect(back.typeNameFormat, raw.typeNameFormat);
    });
  });

  // Every case below runs with no tag in the reader field, so none of them
  // needs a physical card. The tag operations check their documented
  // precondition "There must be a valid session when invoking": the native
  // side has to reject the call with 406 before any tag access.
  group('flutter_nfc_kit-session', () {
    setUp(() async {
      // every case starts from an idle plugin with no session left over
      await FlutterNfcKit.finish();
    });

    testWidgets('nfcAvailability', (WidgetTester tester) async {
      final NFCAvailability availability =
          await FlutterNfcKit.nfcAvailability;
      expect(availability, NFCAvailability.available);
    }, timeout: _sessionTimeout);

    testWidgets('tagStream', (WidgetTester tester) async {
      // With no tag in the field no tag event can be dispatched, so the
      // verifiable contract is the transport: the stream is broadcast and the
      // native plugin owns the event channel feeding it. A missing native
      // handler reports MissingPluginException on subscription.
      final List<Object> errors = <Object>[];
      final Stream<NFCTag> stream = FlutterNfcKit.tagStream;
      expect(stream.isBroadcast, isTrue);
      final StreamSubscription<NFCTag> subscription =
          stream.listen((NFCTag tag) {}, onError: errors.add);
      await Future<void>.delayed(const Duration(seconds: 1));
      await expectLater(subscription.cancel(), completes);
      expect(errors, isEmpty,
          reason: 'the native plugin must accept tag event subscriptions');

      // pin the channel name the native plugin registers its handler on
      final StreamSubscription<dynamic> rawSubscription =
          const EventChannel('flutter_nfc_kit/event')
              .receiveBroadcastStream()
              .listen((dynamic event) {}, onError: errors.add);
      await Future<void>.delayed(const Duration(seconds: 1));
      await expectLater(rawSubscription.cancel(), completes);
      expect(errors, isEmpty,
          reason: 'the native plugin must own the flutter_nfc_kit/event channel');
    }, timeout: _sessionTimeout);

    testWidgets('poll', (WidgetTester tester) async {
      // With no tag in the field the native poll runs up to the requested
      // timeout and reports it instead of failing at once
      final Stopwatch stopwatch = Stopwatch()..start();
      await expectLater(
        FlutterNfcKit.poll(timeout: const Duration(seconds: 2)),
        throwsA(_pollTimeout),
      );
      stopwatch.stop();
      expect(stopwatch.elapsed,
          greaterThanOrEqualTo(const Duration(seconds: 2)));
    }, timeout: _sessionTimeout);

    testWidgets('finish', (WidgetTester tester) async {
      // finish interrupts a poll that is still waiting for a tag: the pending
      // poll is rejected at once instead of running to its own timeout
      final Future<NFCTag> pendingPoll =
          FlutterNfcKit.poll(timeout: const Duration(seconds: 30));
      final Future<void> checkedPoll =
          expectLater(pendingPoll, throwsA(_cancelledByFinish));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final Stopwatch stopwatch = Stopwatch()..start();
      await expectLater(FlutterNfcKit.finish(), completes);
      await checkedPoll;
      stopwatch.stop();
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));

      // finishing again with no session open is a no-op; the iOS-only and
      // Web-only arguments are accepted and ignored on OHOS
      await expectLater(
        FlutterNfcKit.finish(
            iosAlertMessage: 'done',
            iosErrorMessage: 'failed',
            closeWebUSB: true),
        completes,
      );
    }, timeout: _sessionTimeout);

    testWidgets('transceive', (WidgetTester tester) async {
      await expectLater(
          FlutterNfcKit.transceive<String>('00C0000000'),
          throwsA(_noTagPolled));
      await expectLater(
        FlutterNfcKit.transceive<Uint8List>(
            Uint8List.fromList(<int>[0x00, 0xC0, 0x00, 0x00, 0x00]),
            timeout: const Duration(seconds: 1)),
        throwsA(_noTagPolled),
      );
    }, timeout: _sessionTimeout);

    testWidgets('readNDEFRawRecords', (WidgetTester tester) async {
      await expectLater(FlutterNfcKit.readNDEFRawRecords(),
          throwsA(_noTagPolled));
      await expectLater(FlutterNfcKit.readNDEFRawRecords(cached: true),
          throwsA(_noTagPolled));
    }, timeout: _sessionTimeout);

    testWidgets('readNDEFRecords', (WidgetTester tester) async {
      await expectLater(
          FlutterNfcKit.readNDEFRecords(), throwsA(_noTagPolled));
      await expectLater(FlutterNfcKit.readNDEFRecords(cached: true),
          throwsA(_noTagPolled));
    }, timeout: _sessionTimeout);

    testWidgets('writeNDEFRawRecords', (WidgetTester tester) async {
      await expectLater(
        FlutterNfcKit.writeNDEFRawRecords(<NDEFRawRecord>[
          NDEFRawRecord('', '02656e74657374', '54',
              ndef.TypeNameFormat.nfcWellKnown),
        ]),
        throwsA(_noTagPolled),
      );
    }, timeout: _sessionTimeout);

    testWidgets('writeNDEFRecords', (WidgetTester tester) async {
      await expectLater(
        FlutterNfcKit.writeNDEFRecords(<ndef.NDEFRecord>[
          ndef.TextRecord(language: 'en', text: 'nfckit'),
        ]),
        throwsA(_noTagPolled),
      );
    }, timeout: _sessionTimeout);

    testWidgets('makeNdefReadOnly', (WidgetTester tester) async {
      // the destructive success path is never taken: without a session the
      // native side rejects the call before any tag access
      await expectLater(
          FlutterNfcKit.makeNdefReadOnly(), throwsA(_noTagPolled));
    }, timeout: _sessionTimeout);

    testWidgets('authenticateSector', (WidgetTester tester) async {
      await expectLater(
        FlutterNfcKit.authenticateSector<String>(0, keyA: 'A0A1A2A3A4A5'),
        throwsA(_noTagPolled),
      );
      await expectLater(
        FlutterNfcKit.authenticateSector<Uint8List>(1,
            keyB: Uint8List.fromList(<int>[0xB0, 0xB1, 0xB2, 0xB3, 0xB4, 0xB5])),
        throwsA(_noTagPolled),
      );
    }, timeout: _sessionTimeout);

    testWidgets('readBlock', (WidgetTester tester) async {
      await expectLater(FlutterNfcKit.readBlock(0), throwsA(_noTagPolled));
      await expectLater(
        FlutterNfcKit.readBlock(1,
            iso15693Flags: Iso15693RequestFlags(highDataRate: true),
            iso15693ExtendedMode: true),
        throwsA(_noTagPolled),
      );
    }, timeout: _sessionTimeout);

    testWidgets('writeBlock', (WidgetTester tester) async {
      await expectLater(
        FlutterNfcKit.writeBlock<String>(0, '0102030405060708090A0B0C0D0E0F10'),
        throwsA(_noTagPolled),
      );
      await expectLater(
        FlutterNfcKit.writeBlock<Uint8List>(
            1, Uint8List.fromList(<int>[0, 1, 2, 3])),
        throwsA(_noTagPolled),
      );
    }, timeout: _sessionTimeout);

    testWidgets('readSector', (WidgetTester tester) async {
      await expectLater(FlutterNfcKit.readSector(0), throwsA(_noTagPolled));
    }, timeout: _sessionTimeout);

    testWidgets('setIosAlertMessage', (WidgetTester tester) async {
      // iOS-only API: OHOS accepts and ignores it, also with no session open
      await expectLater(
        FlutterNfcKit.setIosAlertMessage('integration test'),
        completes,
      );
    }, timeout: _sessionTimeout);

    // must stay last: it leaves a native result pending on purpose until the
    // finish() call at its end cancels it
    testWidgets('iosRestartPolling', (WidgetTester tester) async {
      // restartPolling exists on iOS only; the OHOS plugin has no handler for
      // it, so the call neither completes nor fails on its own
      final Future<void> pending = FlutterNfcKit.iosRestartPolling();
      bool settled = false;
      unawaited(pending.then((void _) {
        settled = true;
      }, onError: (Object error) {
        settled = true;
      }));
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(settled, isFalse,
          reason: 'restartPolling must not settle without a native handler');

      // the dangling call is cleaned up by finish, which cancels every native
      // result that is still pending
      await expectLater(FlutterNfcKit.finish(), completes);
      await expectLater(pending, throwsA(_cancelledByFinish));
    }, timeout: _sessionTimeout);
  });
}
