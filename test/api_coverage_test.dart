/*
 * Copyright (C) 2025 Huawei Device Co., Ltd.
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

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:ndef/ndef.dart' as ndef;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('flutter_nfc_kit/method');
  const EventChannel eventChannel = EventChannel('flutter_nfc_kit/event');

  Map<String, dynamic> tagJson({
    String type = 'iso7816',
    String id = '04:12:34:56:78:90:AB',
    String standard = 'ISO 14443-4 (Type A)',
    String? hiLayerResponse,
    String? protocolInfo,
    String? applicationData,
    String? manufacturer,
    String? systemCode,
    String? dsfId,
    String? webUSBCustomProbeData,
  }) {
    return {
      'type': type,
      'id': id,
      'standard': standard,
      'atqa': '0400',
      'sak': '20',
      'historicalBytes': '',
      'protocolInfo': protocolInfo,
      'applicationData': applicationData,
      'hiLayerResponse': hiLayerResponse,
      'manufacturer': manufacturer,
      'systemCode': systemCode,
      'dsfId': dsfId,
      'ndefAvailable': true,
      'ndefType': 'Type 4',
      'ndefCapacity': 8192,
      'ndefWritable': true,
      'ndefCanMakeReadOnly': false,
      'webUSBCustomProbeData': webUSBCustomProbeData,
      'mifareInfo': null,
    };
  }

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

  group('readNDEFRecords (decoded)', () {
    // well-known text record: flag 0x02 + "en" + "Hello World"
    const textRecordJson =
        '[{"identifier":"","payload":"02656E48656C6C6F20576F726C64","type":"54","typeNameFormat":"nfcWellKnown"}]';

    test('should decode well-known text records into ndef.TextRecord',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        if (methodCall.method == 'readNDEF') {
          expect(methodCall.arguments['cached'], false);
          return textRecordJson;
        }
        return null;
      });

      final records = await FlutterNfcKit.readNDEFRecords();
      expect(records.length, 1);
      final record = records[0];
      expect(record, isA<ndef.TextRecord>());
      expect((record as ndef.TextRecord).text, 'Hello World');
      expect(record.language, 'en');
      expect(record.decodedType, 'T');
    });

    test('should forward cached flag to platform', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        if (methodCall.method == 'readNDEF') {
          expect(methodCall.arguments['cached'], true);
          return textRecordJson;
        }
        return null;
      });

      final records = await FlutterNfcKit.readNDEFRecords(cached: true);
      expect(records.length, 1);
    });

    test('should return empty list when tag has no NDEF records', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        if (methodCall.method == 'readNDEF') {
          return '[]';
        }
        return null;
      });

      final records = await FlutterNfcKit.readNDEFRecords();
      expect(records, isEmpty);
    });

    test('should propagate platform exception', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        if (methodCall.method == 'readNDEF') {
          throw PlatformException(code: '406', message: 'No tag polled');
        }
        return null;
      });

      expect(
        () async => await FlutterNfcKit.readNDEFRecords(),
        throwsA(isA<PlatformException>()),
      );
    });
  });

  group('writeNDEFRecords (decoded)', () {
    test('should encode ndef records and forward raw JSON to platform',
        () async {
      List<dynamic>? writtenList;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        if (methodCall.method == 'writeNDEF') {
          writtenList =
              jsonDecode(methodCall.arguments['data'] as String) as List<dynamic>;
          return null;
        }
        return null;
      });

      await FlutterNfcKit.writeNDEFRecords(
          [ndef.TextRecord(text: 'Hello World', language: 'en')]);

      expect(writtenList, isNotNull);
      expect(writtenList!.length, 1);
      final written = writtenList![0] as Map<String, dynamic>;
      expect(written['identifier'], '');
      expect(written['type'], '54');
      expect(written['typeNameFormat'], 'nfcWellKnown');
      expect(written['payload'], '02656e48656c6c6f20576f726c64');
    });

    test('should write multiple records preserving order', () async {
      List<dynamic>? writtenList;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        if (methodCall.method == 'writeNDEF') {
          writtenList =
              jsonDecode(methodCall.arguments['data'] as String) as List<dynamic>;
          return null;
        }
        return null;
      });

      await FlutterNfcKit.writeNDEFRecords([
        ndef.TextRecord(text: 'Hello World', language: 'en'),
        ndef.UriRecord.fromString('https://example.com'),
      ]);

      expect(writtenList, isNotNull);
      expect(writtenList!.length, 2);
      expect(writtenList![0]['type'], '54');
      expect(writtenList![0]['typeNameFormat'], 'nfcWellKnown');
      expect(writtenList![1]['type'], '55');
      // prefix index 0x04 == "https://" in the NDEF URI prefix table
      expect(writtenList![1]['payload'], startsWith('04'));
    });
  });

  group('NDEFRecordConvert.fromRaw', () {
    test('should decode well-known text raw record', () {
      final raw = NDEFRawRecord(
        '',
        '02656E48656C6C6F20576F726C64',
        '54',
        ndef.TypeNameFormat.nfcWellKnown,
      );

      final decoded = NDEFRecordConvert.fromRaw(raw);
      expect(decoded, isA<ndef.TextRecord>());
      final textRecord = decoded as ndef.TextRecord;
      expect(textRecord.text, 'Hello World');
      expect(textRecord.language, 'en');
    });

    test('should decode well-known URI raw record', () {
      // prefix index 0x00 (empty prefix) + "example.com"
      final raw = NDEFRawRecord(
        '',
        '006578616D706C652E636F6D',
        '55',
        ndef.TypeNameFormat.nfcWellKnown,
      );

      final decoded = NDEFRecordConvert.fromRaw(raw);
      expect(decoded, isA<ndef.UriRecord>());
      expect((decoded as ndef.UriRecord).uriString, 'example.com');
    });

    test('should pass identifier through when non-empty', () {
      final raw = NDEFRawRecord(
        'AABB',
        '02656E48656C6C6F20576F726C64',
        '54',
        ndef.TypeNameFormat.nfcWellKnown,
      );

      final decoded = NDEFRecordConvert.fromRaw(raw);
      expect(decoded.id, Uint8List.fromList([0xAA, 0xBB]));
    });

    test('should round-trip with toRaw', () {
      final original = ndef.TextRecord(text: 'flutter', language: 'en');
      final raw = original.toRaw();
      final decoded = NDEFRecordConvert.fromRaw(raw);
      expect(decoded, isA<ndef.TextRecord>());
      expect((decoded as ndef.TextRecord).text, 'flutter');
      expect(decoded.language, 'en');
    });
  });

  group('NFCTag optional metadata fields', () {
    test('should parse ISO 14443-4B fields (protocolInfo / applicationData / hiLayerResponse)', () {
      final tag = NFCTag.fromJson(tagJson(
        protocolInfo: '03 44 01 02 03 04',
        applicationData: 'C00123AB',
        hiLayerResponse: '04A0',
      ));

      expect(tag.protocolInfo, '03 44 01 02 03 04');
      expect(tag.applicationData, 'C00123AB');
      expect(tag.hiLayerResponse, '04A0');
    });

    test('should parse ISO 18092 fields (manufacturer / systemCode)', () {
      final tag = NFCTag.fromJson(tagJson(
        type: 'iso18092',
        standard: 'ISO 18092 (NFC)',
        manufacturer: 'Sony',
        systemCode: '12FC',
      ));

      expect(tag.manufacturer, 'Sony');
      expect(tag.systemCode, '12FC');
    });

    test('should parse dsfId for ISO 15693 tags', () {
      final tag = NFCTag.fromJson(tagJson(
        type: 'iso15693',
        standard: 'ISO 15693',
        dsfId: '3F',
      ));

      expect(tag.dsfId, '3F');
    });

    test('should parse webUSBCustomProbeData for webusb tags', () {
      final tag = NFCTag.fromJson(tagJson(
        type: 'webusb',
        id: '05ac:0215',
        standard: 'nfc-im-webusb-protocol',
        webUSBCustomProbeData: '01FF',
      ));

      expect(tag.type, NFCTagType.webusb);
      expect(tag.webUSBCustomProbeData, '01FF');
    });

    test('should keep optional metadata fields null when absent', () {
      final tag = NFCTag.fromJson(tagJson());

      expect(tag.hiLayerResponse, isNull);
      expect(tag.protocolInfo, isNull);
      expect(tag.applicationData, isNull);
      expect(tag.manufacturer, isNull);
      expect(tag.systemCode, isNull);
      expect(tag.dsfId, isNull);
      expect(tag.webUSBCustomProbeData, isNull);
    });

    test('toJson should preserve optional metadata fields', () {
      final tag = NFCTag.fromJson(tagJson(
        protocolInfo: '03 44',
        applicationData: 'C0',
        hiLayerResponse: '04',
        manufacturer: 'Sony',
        systemCode: '12FC',
        dsfId: '3F',
        webUSBCustomProbeData: '01FF',
      ));

      final json = tag.toJson();
      expect(json['protocolInfo'], '03 44');
      expect(json['applicationData'], 'C0');
      expect(json['hiLayerResponse'], '04');
      expect(json['manufacturer'], 'Sony');
      expect(json['systemCode'], '12FC');
      expect(json['dsfId'], '3F');
      expect(json['webUSBCustomProbeData'], '01FF');
    });
  });

  group('tagStream', () {
    test('should decode NFCTag events emitted from platform', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
        eventChannel,
        MockStreamHandler.inline(
          onListen: (arguments, events) {
            events.success(jsonEncode(tagJson(
              id: '04:82:31:1A:2B:3C',
              webUSBCustomProbeData: '42',
            )));
          },
        ),
      );

      final tag = await FlutterNfcKit.tagStream.first;
      expect(tag.id, '04:82:31:1A:2B:3C');
      expect(tag.type, NFCTagType.iso7816);
      expect(tag.webUSBCustomProbeData, '42');
    });
  });
}
