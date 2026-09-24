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

@TestOn('chrome')
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit_web.dart';
import 'package:flutter_nfc_kit/webusb_interop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FlutterNfcKitWeb', () {
    test('registerWith should install method call handler without error', () {
      FlutterNfcKitWeb.registerWith(Registrar());
    });

    group('handleMethodCall', () {
      final FlutterNfcKitWeb plugin = FlutterNfcKitWeb();

      test('getNFCAvailability should probe navigator.usb presence', () async {
        final result = await plugin
            .handleMethodCall(const MethodCall('getNFCAvailability'));
        // headless test browser may or may not expose WebUSB
        expect(result, anyOf('available', 'not_supported'));
      });

      test('poll should reject when no device can be requested', () {
        expect(
          plugin.handleMethodCall(const MethodCall('poll', {
            'timeout': 100,
            'probeWebUSBMagic': false,
          })),
          throwsA(anything),
        );
      });

      test('transceive with invalid data type should throw 400', () {
        expect(
          plugin.handleMethodCall(
              const MethodCall('transceive', {'data': 123})),
          throwsA(isA<PlatformException>()
              .having((e) => e.code, 'code', '400')),
        );
      });

      test('transceive without polled device should throw 406', () {
        expect(
          plugin.handleMethodCall(
              const MethodCall('transceive', {'data': '00A4040000'})),
          throwsA(isA<PlatformException>()
              .having((e) => e.code, 'code', '406')),
        );
      });

      test('finish without polled device should complete silently', () async {
        await plugin.handleMethodCall(
            const MethodCall('finish', {'closeWebUSB': false}));
      });

      test('unsupported method should throw 501', () {
        expect(
          plugin.handleMethodCall(const MethodCall('readNDEF')),
          throwsA(isA<PlatformException>()
              .having((e) => e.code, 'code', '501')),
        );
      });
    });
  });

  group('WebUSB', () {
    test('poll should throw when no device is available', () {
      expect(WebUSB.poll(100, false), throwsA(anything));
    });

    test('transceive should throw 406 when no device polled', () {
      expect(
        WebUSB.transceive('00A4040000'),
        throwsA(
            isA<PlatformException>().having((e) => e.code, 'code', '406')),
      );
    });

    test('finish without device should be a no-op', () async {
      await WebUSB.finish(false);
      await WebUSB.finish(true);
    });

    test('customProbeData should be readable and writable', () {
      WebUSB.customProbeData = '01FF';
      expect(WebUSB.customProbeData, '01FF');
      WebUSB.customProbeData = '';
    });

    test('onDisconnect callback should be invocable', () {
      var called = false;
      WebUSB.onDisconnect = () => called = true;
      WebUSB.onDisconnect?.call();
      expect(called, true);
      WebUSB.onDisconnect = null;
    });
  });
}
