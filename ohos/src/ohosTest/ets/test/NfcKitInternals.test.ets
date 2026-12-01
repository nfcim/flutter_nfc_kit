/*
 * Copyright (C) 2026 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 *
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

import { describe, it, expect } from '@ohos/hypium';
import { tag } from '@kit.ConnectivityKit';
import FlutterNfcKitPlugin from '../../../main/ets/components/plugin/FlutterNfcKitPlugin';
import { MockMethodResult, MockEventSink, waitUntil } from './NfcKitMocks';

export default function internalsTest() {
  describe('FlutterNfcKitCodecTest', () => {
    it('helper_hexToBytes_convertsHexStrings', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.hexToBytes('')).assertDeepEquals([]);
      expect(p.hexToBytes('0A0B')).assertDeepEquals([10, 11]);
      expect(p.hexToBytes('ABC')).assertDeepEquals([0x0A, 0xBC]);
      expect(p.hexToBytes('0A-0B 0C')).assertDeepEquals([10, 11, 12]);
      expect(p.hexToBytes('ffFF')).assertDeepEquals([255, 255]);
    });

    it('helper_arrayToHexString_formatsBytes', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.arrayToHexString([])).assertEqual('');
      expect(p.arrayToHexString([0x0A, 0xB2])).assertEqual('0ab2');
      expect(p.arrayToHexString([255])).assertEqual('ff');
    });

    it('helper_byteToHexString_padsSingleByte', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.byteToHexString(10)).assertEqual('0a');
      expect(p.byteToHexString(255)).assertEqual('ff');
    });
  });

  describe('FlutterNfcKitBitmaskTest', () => {
    it('helper_buildDiscTechFromBitmask_mapsAllBits', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.buildDiscTechFromBitmask(0x1)).assertDeepEquals([tag.NFC_A]);
      expect(p.buildDiscTechFromBitmask(0x2)).assertDeepEquals([tag.NFC_B]);
      expect(p.buildDiscTechFromBitmask(0x4)).assertDeepEquals([tag.NFC_F]);
      expect(p.buildDiscTechFromBitmask(0x8)).assertDeepEquals([tag.NFC_V]);
      expect(p.buildDiscTechFromBitmask(0x3)).assertDeepEquals([tag.NFC_A, tag.NFC_B]);
      expect(p.buildDiscTechFromBitmask(0)).assertDeepEquals([tag.NFC_A, tag.NFC_B, tag.NFC_F, tag.NFC_V]);
    });

    it('helper_arraysEqual_comparesContent', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.arraysEqual(null, [1])).assertFalse();
      expect(p.arraysEqual([1], [1, 2])).assertFalse();
      expect(p.arraysEqual([1, 2], [1, 3])).assertFalse();
      expect(p.arraysEqual([1, 2], [1, 2])).assertTrue();
      expect(p.arraysEqual([], [])).assertTrue();
    });
  });

  describe('FlutterNfcKitEnumMappingTest', () => {
    it('helper_convertStringToTnf_mapsAndroidNames', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.convertStringToTnf('empty')).assertEqual(tag.TnfType.TNF_EMPTY);
      expect(p.convertStringToTnf('nfcWellKnown')).assertEqual(tag.TnfType.TNF_WELL_KNOWN);
      expect(p.convertStringToTnf('media')).assertEqual(tag.TnfType.TNF_MEDIA);
      expect(p.convertStringToTnf('absoluteURI')).assertEqual(tag.TnfType.TNF_ABSOLUTE_URI);
      expect(p.convertStringToTnf('nfcExternal')).assertEqual(tag.TnfType.TNF_EXT_APP);
      expect(p.convertStringToTnf('unknown')).assertEqual(tag.TnfType.TNF_UNKNOWN);
      expect(p.convertStringToTnf('unchanged')).assertEqual(tag.TnfType.TNF_UNCHANGED);
      expect(p.convertStringToTnf('bogus')).assertNull();
    });

    it('helper_convertTnfToString_mapsHarmonyEnums', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.convertTnfToString(tag.TnfType.TNF_EMPTY)).assertEqual('empty');
      expect(p.convertTnfToString(tag.TnfType.TNF_WELL_KNOWN)).assertEqual('nfcWellKnown');
      expect(p.convertTnfToString(tag.TnfType.TNF_MEDIA)).assertEqual('media');
      expect(p.convertTnfToString(tag.TnfType.TNF_ABSOLUTE_URI)).assertEqual('absoluteURI');
      expect(p.convertTnfToString(tag.TnfType.TNF_EXT_APP)).assertEqual('nfcExternal');
      expect(p.convertTnfToString(tag.TnfType.TNF_UNKNOWN)).assertEqual('unknown');
      expect(p.convertTnfToString(tag.TnfType.TNF_UNCHANGED)).assertEqual('unchanged');
    });

    it('helper_getMifareClassicTypeString_mapsAllTypes', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.getMifareClassicTypeString(tag.MifareClassicType.TYPE_UNKNOWN)).assertEqual('MIFARE_UNKNOWN');
      expect(p.getMifareClassicTypeString(tag.MifareClassicType.TYPE_CLASSIC)).assertEqual('MIFARE_CLASSIC');
      expect(p.getMifareClassicTypeString(tag.MifareClassicType.TYPE_PLUS)).assertEqual('MIFARE_PLUS');
      expect(p.getMifareClassicTypeString(tag.MifareClassicType.TYPE_PRO)).assertEqual('MIFARE_PRO');
    });

    it('helper_getMifareUltralightInfo_reportsGeometry', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const light: ESObject = p.getMifareUltralightInfo(tag.MifareUltralightType.TYPE_ULTRALIGHT);
      expect(light['type']).assertEqual('MIFARE_ULTRALIGHT');
      expect(light['size']).assertEqual(64);
      expect(light['blockCount']).assertEqual(16);
      const typeC: ESObject = p.getMifareUltralightInfo(tag.MifareUltralightType.TYPE_ULTRALIGHT_C);
      expect(typeC['type']).assertEqual('MIFARE_ULTRALIGHT_C');
      expect(typeC['size']).assertEqual(192);
      expect(typeC['blockCount']).assertEqual(48);
    });

    it('helper_convertNfcForumTypeToString_mapsForumTypes', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.convertNfcForumTypeToString(tag.NfcForumType.NFC_FORUM_TYPE_1)).assertEqual('Type 1');
      expect(p.convertNfcForumTypeToString(tag.NfcForumType.NFC_FORUM_TYPE_2)).assertEqual('Type 2');
      expect(p.convertNfcForumTypeToString(tag.NfcForumType.NFC_FORUM_TYPE_3)).assertEqual('Type 3');
      expect(p.convertNfcForumTypeToString(tag.NfcForumType.NFC_FORUM_TYPE_4)).assertEqual('Type 4');
      expect(p.convertNfcForumTypeToString(tag.NfcForumType.MIFARE_CLASSIC)).assertEqual('MIFARE Classic');
    });
  });

  describe('FlutterNfcKitErrorMappingTest', () => {
    it('helper_extractErrorMessage_handlesAllShapes', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.extractErrorMessage(new Error('boom'))).assertEqual('boom');
      expect(p.extractErrorMessage('plain')).assertEqual('plain');
      const withMessage: ESObject = { message: 'from message' };
      expect(p.extractErrorMessage(withMessage)).assertEqual('from message');
      const withCode: ESObject = { code: 801 };
      expect(p.extractErrorMessage(withCode)).assertEqual('Error code: 801');
      const opaque: ESObject = { a: 1 };
      expect(p.extractErrorMessage(opaque)).assertEqual('{"a":1}');
      expect(p.extractErrorMessage(42)).assertEqual('42');
    });

    it('helper_handleTransceiveError_mapsErrorCodes', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const cases: string[][] = [
        ['something 3100201 happened', '503'],
        ['something 3100204 happened', '500'],
        ['something 401 happened', '400'],
        ['something 201 happened', '403'],
        ['operation timeout reached', '408'],
        ['Communication broken', '500'],
        ['the tag was removed', '503'],
        ['feature not supported here', '405'],
        ['bad command format', '400'],
        ['anything else', '500'],
      ];
      for (const entry of cases) {
        const result: MockMethodResult = new MockMethodResult();
        p.handleTransceiveError(new Error(entry[0]), 'transceive', result);
        expect(result.errorCode).assertEqual(entry[1]);
      }
    });

    it('helper_handleMifareError_mapsErrorCodes', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const cases: string[][] = [
        ['something 3100201 happened', '503'],
        ['something 3100204 happened', '500'],
        ['something 401 happened', '400'],
        ['something 201 happened', '403'],
        ['Communication broken', '500'],
        ['the tag was removed', '503'],
        ['feature not supported', '405'],
        ['not authenticated yet', '401'],
        ['authentication failed', '401'],
        ['anything else', '500'],
      ];
      for (const entry of cases) {
        const result: MockMethodResult = new MockMethodResult();
        p.handleMifareError(new Error(entry[0]), 'block read', result);
        expect(result.errorCode).assertEqual(entry[1]);
      }
    });

    it('helper_setTransceiveTimeout_isBestEffort', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      let appliedTimeout: number = -1;
      const withTimeout: ESObject = {
        setTimeout: (value: number): void => {
          appliedTimeout = value;
        },
      };
      p.setTransceiveTimeout(withTimeout, 2500);
      expect(appliedTimeout).assertEqual(2500);
      const withoutTimeout: ESObject = { name: 'plain' };
      p.setTransceiveTimeout(withoutTimeout, 2500);
      expect(true).assertTrue();
    });
  });

  describe('FlutterNfcKitCanonicalizeTest', () => {
    it('helper_canonicalizeTransceiveData_acceptsStringBytesAndArray', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.canonicalizeTransceiveData('0a0b')).assertDeepEquals([10, 11]);
      expect(p.canonicalizeTransceiveData(new Uint8Array([10, 11]))).assertDeepEquals([10, 11]);
      expect(p.canonicalizeTransceiveData([10, 11])).assertDeepEquals([10, 11]);
      expect(p.canonicalizeTransceiveData(42)).assertNull();
    });

    it('helper_canonicalizeKeyData_acceptsStringAndArray', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      expect(p.canonicalizeKeyData(null)).assertNull();
      expect(p.canonicalizeKeyData('')).assertNull();
      expect(p.canonicalizeKeyData('ffff')).assertDeepEquals([255, 255]);
      expect(p.canonicalizeKeyData([])).assertNull();
      expect(p.canonicalizeKeyData([255, 255])).assertDeepEquals([255, 255]);
      expect(p.canonicalizeKeyData(42)).assertNull();
    });
  });

  describe('FlutterNfcKitPendingDeliveryTest', () => {
    it('helper_deliverPendingTagData_sendsWhenSinkReady', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const sink: MockEventSink = new MockEventSink();
      p.eventSink = sink;
      p.isEventSinkReady = true;
      p.pendingTagData = '{"id":"01"}';
      p.deliverPendingTagData();
      expect(sink.successValues.length).assertEqual(1);
      expect(p.pendingTagData == null).assertTrue();
    });

    it('helper_deliverPendingTagData_swallowsSinkFailure', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const sink: MockEventSink = new MockEventSink();
      sink.shouldThrow = true;
      p.eventSink = sink;
      p.isEventSinkReady = true;
      p.pendingTagData = '{"id":"01"}';
      p.deliverPendingTagData();
      expect(p.pendingTagData == null).assertTrue();
    });

    it('helper_deliverPendingTagData_noopWithoutConditions', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.pendingTagData = '{"id":"01"}';
      p.deliverPendingTagData();
      expect(p.pendingTagData != null).assertTrue();
    });

    it('helper_retryPendingTagDelivery_succeedsWhenSinkAppears', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.pendingTagData = '{"id":"02"}';
      p.retryPendingTagDelivery(2000);
      await waitUntil(() => p.pendingTagData != null, 300);
      const sink: MockEventSink = new MockEventSink();
      p.eventSink = sink;
      p.isEventSinkReady = true;
      const delivered: boolean = await waitUntil(() => sink.successValues.length > 0, 2000);
      expect(delivered).assertTrue();
    });

    it('helper_retryPendingTagDelivery_givesUpAfterDeadline', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.pendingTagData = '{"id":"03"}';
      p.retryPendingTagDelivery(1000);
      const givenUp: boolean = await waitUntil(() => p.pendingTagData == null, 3000);
      expect(givenUp).assertTrue();
    });
  });

  describe('FlutterNfcKitTagUtilTest', () => {
    it('helper_disconnectCachedTagTechnologies_clearsAllCaches', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const stub: ESObject = { marker: 1 };
      p.mifareClassicTechnology = stub;
      p.mifareUltralightTechnology = stub;
      p.ndefTechnology = stub;
      p.disconnectCachedTagTechnologies();
      expect(p.mifareClassicTechnology == null).assertTrue();
      expect(p.mifareUltralightTechnology == null).assertTrue();
      expect(p.ndefTechnology == null).assertTrue();
    });

    it('helper_blockToSector_mapsClassicLayout', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fakeMifare: ESObject = {
        getSectorCount: (): number => 4,
        getBlockCountInSector: (): number => 4,
      };
      expect(p.blockToSector(fakeMifare, 0)).assertEqual(0);
      expect(p.blockToSector(fakeMifare, 5)).assertEqual(1);
      expect(p.blockToSector(fakeMifare, 15)).assertEqual(3);
      expect(p.blockToSector(fakeMifare, 16)).assertEqual(-1);
    });

    it('helper_sectorToBlock_accumulatesBlockOffsets', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fakeMifare: ESObject = {
        getBlockCountInSector: (): number => 4,
      };
      expect(p.sectorToBlock(fakeMifare, 0)).assertEqual(0);
      expect(p.sectorToBlock(fakeMifare, 2)).assertEqual(8);
    });

    it('helper_getTotalBlockCount_sumsSectorBlocks', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fakeMifare: ESObject = {
        getSectorCount: (): number => 4,
        getBlockCountInSector: (): number => 4,
      };
      expect(p.getTotalBlockCount(fakeMifare)).assertEqual(16);
    });
  });
}
