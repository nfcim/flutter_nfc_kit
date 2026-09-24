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

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:ndef/ndef.dart' as ndef;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('flutter_nfc_kit/method');
  const EventChannel eventChannel = EventChannel('flutter_nfc_kit/event');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(eventChannel, null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(eventChannel, null);
  });

  group('并发场景', () {
    test('should handle concurrent transceive calls', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        if (methodCall.method == 'transceive') {
          final data = methodCall.arguments['data'] as String;
          return '$data:9000';
        }
        return null;
      });

      final results = await Future.wait([
        FlutterNfcKit.transceive<String>('00A4040000'),
        FlutterNfcKit.transceive<String>('00B2010C1D'),
        FlutterNfcKit.transceive<String>('00A4040007A0000002471001'),
      ]);

      expect(results.length, 3);
      expect(results[0], '00A4040000:9000');
      expect(results[1], '00B2010C1D:9000');
      expect(results[2], '00A4040007A0000002471001:9000');
    });

    test('should handle concurrent NDEF read and write', () async {
      var writeCount = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        switch (methodCall.method) {
          case 'readNDEF':
            return '[{"identifier":"","payload":"02656E6C6F6721","type":"54","typeNameFormat":"nfcWellKnown"}]';
          case 'writeNDEF':
            writeCount++;
            return null;
        }
        return null;
      });

      final results = await Future.wait([
        FlutterNfcKit.readNDEFRawRecords(),
        FlutterNfcKit.writeNDEFRawRecords([
          NDEFRawRecord(
              '', '02656E6C6F6721', '54', ndef.TypeNameFormat.nfcWellKnown)
        ]),
        FlutterNfcKit.readNDEFRecords(),
      ]);

      expect((results[0] as List<NDEFRawRecord>).length, 1);
      expect(writeCount, 1);
      expect((results[2] as List).length, 1);
    });

    test('should handle concurrent block reads across indexes', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        if (methodCall.method == 'readBlock') {
          final index = methodCall.arguments['index'] as int;
          return Uint8List.fromList([index, 0x01, 0x02, 0x03]);
        }
        return null;
      });

      final results = await Future.wait(
          [1, 2, 3, 4].map((i) => FlutterNfcKit.readBlock(i)));

      expect(results.length, 4);
      for (var i = 0; i < results.length; i++) {
        expect(results[i].first, i + 1);
      }
    });

    test('should support multiple concurrent tagStream listeners', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
        eventChannel,
        MockStreamHandler.inline(
          onListen: (arguments, events) {
            events.success(
                '{"type":"iso7816","id":"04:11:22:33","standard":"ISO 14443-4 (Type A)"}');
          },
        ),
      );

      // 同一条广播流上挂两个并发监听者（每次访问 tagStream getter
      // 会创建新的 receiveBroadcastStream，其 message handler 为单槽位，
      // 两条独立流无法并存，多监听必须共享同一条流）
      final Stream<NFCTag> stream = FlutterNfcKit.tagStream;
      final first = stream.first;
      final second = stream.first;
      final tags = await Future.wait([first, second]);

      expect(tags[0].id, '04:11:22:33');
      expect(tags[1].id, '04:11:22:33');
    });
  });
}
