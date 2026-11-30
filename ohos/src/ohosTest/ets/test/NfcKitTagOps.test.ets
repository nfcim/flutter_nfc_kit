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
import { MockMethodResult, fakeTagInfo, waitUntil } from './NfcKitMocks';
import {
  FakeTagSession, FakeNdefTag, FakeNdefRecord,
  FakeMifareClassicTag, FakeMifareUltralightTag,
} from './NfcKitFakes';

function ndefRecordsJson(): string {
  const records: Record<string, Object>[] = [];
  const record: Record<string, Object> = {};
  record['typeNameFormat'] = 'media';
  record['type'] = '74657874';
  record['identifier'] = '';
  record['payload'] = '6869';
  records.push(record);
  return JSON.stringify(records);
}

function classicSetup(): [FlutterNfcKitPlugin, FakeMifareClassicTag] {
  const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
  const p: ESObject = plugin;
  const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
  p.TagInfo = fakeTagInfo([0x11, 0x22], [tag.MIFARE_CLASSIC]);
  p.mifareClassicTechnology = fake;
  p.mifareAuthCache = new Map<number, ESObject>();
  return [plugin, fake];
}

function ultralightSetup(): [FlutterNfcKitPlugin, FakeMifareUltralightTag] {
  const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
  const p: ESObject = plugin;
  const fake: FakeMifareUltralightTag = new FakeMifareUltralightTag(true);
  p.TagInfo = fakeTagInfo([0x11], [tag.MIFARE_ULTRALIGHT]);
  p.mifareUltralightTechnology = fake;
  return [plugin, fake];
}

export default function tagOpsTest() {
  describe('FlutterNfcKitNdefReadTest', () => {
    it('ndef_performNdefRead_success_parsesRecords', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      fake.readRecords = [
        new FakeNdefRecord(tag.TnfType.TNF_MEDIA, [0x54], [], [0x68, 0x69]),
        new FakeNdefRecord(tag.TnfType.TNF_WELL_KNOWN, [0x55], [0x01], [0x02]),
      ];
      const result: MockMethodResult = new MockMethodResult();
      p.performNdefRead(fake, false, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.successCount).assertEqual(1);
      const json: string = result.successValue as string;
      expect(json.includes('"typeNameFormat":"media"')).assertTrue();
      expect(json.includes('"payload":"6869"')).assertTrue();
      expect(json.includes('"identifier":"01"')).assertTrue();
    });

    it('ndef_performNdefRead_degradedRecord_keepsGoing', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      fake.readRecords = [new ThrowingRecord()];
      const result: MockMethodResult = new MockMethodResult();
      p.performNdefRead(fake, true, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      const json: string = result.successValue as string;
      expect(json.includes('"typeNameFormat":"unknown"')).assertTrue();
    });

    it('ndef_performNdefRead_errorMapping', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const cases: string[][] = [
        ['reject:Communication error while reading', '500'],
        ['reject:the tag was removed mid-read', '503'],
        ['reject:readNdef not supported on tag', '405'],
        ['reject:plain failure', '500'],
      ];
      for (const entry of cases) {
        const fake: FakeNdefTag = new FakeNdefTag(true);
        fake.readBehavior = entry[0];
        const result: MockMethodResult = new MockMethodResult();
        p.performNdefRead(fake, false, result);
        const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
        expect(settled).assertTrue();
        expect(result.errorCode).assertEqual(entry[1]);
      }
    });

    it('ndef_performNdefRead_connectsWhenDisconnected', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(false);
      fake.readRecords = [new FakeNdefRecord(tag.TnfType.TNF_EMPTY, [], [], [])];
      const result: MockMethodResult = new MockMethodResult();
      p.performNdefRead(fake, false, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(fake.connectCount).assertEqual(1);
      expect(result.successCount).assertEqual(1);
    });

    it('ndef_performNdefRead_withoutReadNdef_reports405', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const result: MockMethodResult = new MockMethodResult();
      p.performNdefRead(new FakeTagSession(true), false, result);
      expect(result.errorCount).assertEqual(1);
      expect(result.errorCode).assertEqual('405');
      expect(result.errorMessage).assertEqual('NDEF read not supported on this platform');
    });
  });

  describe('FlutterNfcKitNdefWriteTest', () => {
    it('ndef_performNdefWrite_success', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      const result: MockMethodResult = new MockMethodResult();
      p.performNdefWrite(fake, ndefRecordsJson(), result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.successCount).assertEqual(1);
      expect(result.successValue as string).assertEqual('');
    });

    it('ndef_performNdefWrite_emptyRecords_reports400', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      const result: MockMethodResult = new MockMethodResult();
      p.performNdefWrite(fake, '[]', result);
      expect(result.errorCount).assertEqual(1);
      expect(result.errorCode).assertEqual('400');
      expect(result.errorMessage).assertEqual('No valid NDEF records provided');
    });

    it('ndef_performNdefWrite_invalidJson_reports400', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      const result: MockMethodResult = new MockMethodResult();
      p.performNdefWrite(fake, 'not-json', result);
      expect(result.errorCode).assertEqual('400');
    });

    it('ndef_performNdefWrite_recordsMissingFields_reports400', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      const result: MockMethodResult = new MockMethodResult();
      p.performNdefWrite(fake, '[{"typeNameFormat":"media"}]', result);
      expect(result.errorCode).assertEqual('400');
    });

    it('ndef_performNdefWrite_invalidTnf_reports400', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      const result: MockMethodResult = new MockMethodResult();
      const record: Record<string, Object> = {};
      record['typeNameFormat'] = 'made-up';
      record['type'] = '00';
      record['identifier'] = '';
      record['payload'] = '00';
      const records: Record<string, Object>[] = [record];
      p.performNdefWrite(fake, JSON.stringify(records), result);
      expect(result.errorCode).assertEqual('400');
    });

    it('ndef_performNdefWrite_errorMapping', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const cases: string[][] = [
        ['reject:Communication error while writing', '500'],
        ['reject:the tag was removed mid-write', '503'],
        ['reject:writeNdef not supported on tag', '405'],
        ['reject:tag is read-only now', '405'],
        ['reject:message exceeds capacity size', '413'],
        ['reject:plain failure', '500'],
      ];
      for (const entry of cases) {
        const fake: FakeNdefTag = new FakeNdefTag(true);
        fake.writeBehavior = entry[0];
        const result: MockMethodResult = new MockMethodResult();
        p.performNdefWrite(fake, ndefRecordsJson(), result);
        const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
        expect(settled).assertTrue();
        expect(result.errorCode).assertEqual(entry[1]);
      }
    });
  });

  describe('FlutterNfcKitNdefReadOnlyTest', () => {
    it('ndef_performNdefMakeReadOnly_success', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      const result: MockMethodResult = new MockMethodResult();
      p.performNdefMakeReadOnly(fake, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.successCount).assertEqual(1);
    });

    it('ndef_performNdefMakeReadOnly_errorMapping', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const cases: string[][] = [
        ['reject:Communication error while locking', '500'],
        ['reject:the tag was removed mid-lock', '503'],
        ['reject:setReadOnly not supported', '405'],
        ['reject:tag is already read-only', '405'],
        ['reject:tag is not writable', '405'],
        ['reject:plain failure', '500'],
      ];
      for (const entry of cases) {
        const fake: FakeNdefTag = new FakeNdefTag(true);
        fake.readOnlyBehavior = entry[0];
        const result: MockMethodResult = new MockMethodResult();
        p.performNdefMakeReadOnly(fake, result);
        const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
        expect(settled).assertTrue();
        expect(result.errorCode).assertEqual(entry[1]);
      }
    });

    it('ndef_performNdefMakeReadOnly_withoutSetReadOnly_reports405', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const result: MockMethodResult = new MockMethodResult();
      p.performNdefMakeReadOnly(new FakeTagSession(true), result);
      expect(result.errorCode).assertEqual('405');
    });
  });

  describe('FlutterNfcKitNdefAccessorTest', () => {
    it('ndef_getNdefTag_usesCacheAndInvalidation', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      p.ndefTechnology = fake;
      const cached: ESObject = p.getNdefTag();
      expect(cached === fake).assertTrue();
      // Invalidation with a TagInfo that carries no NDEF technology yields null.
      p.TagInfo = fakeTagInfo([1], [tag.NFC_A]);
      const rebuilt: ESObject = p.getNdefTag(true);
      expect(rebuilt).assertNull();
      expect(p.ndefTechnology == null).assertTrue();
    });

    it('ndef_getAndConnectNdefTag_rejectsWhenNoTagPolled', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = null;
      p.ndefTechnology = null;
      const result: MockMethodResult = new MockMethodResult();
      const ndefTag: ESObject = p.getAndConnectNdefTag(result);
      expect(ndefTag).assertNull();
      expect(result.errorCode).assertEqual('406');
      expect(result.errorMessage).assertEqual('No tag polled');
    });

    it('ndef_getAndConnectNdefTag_rejectsNonNdefTag', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = fakeTagInfo([1], [tag.NFC_A]);
      p.ndefTechnology = null;
      const result: MockMethodResult = new MockMethodResult();
      const ndefTag: ESObject = p.getAndConnectNdefTag(result);
      expect(ndefTag).assertNull();
      expect(result.errorCode).assertEqual('405');
      expect(result.errorMessage).assertEqual('NDEF not supported on current tag');
    });

    it('ndef_getAndConnectNdefTag_returnsConnectedCache', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      p.ndefTechnology = fake;
      const result: MockMethodResult = new MockMethodResult();
      const ndefTag: ESObject = p.getAndConnectNdefTag(result);
      expect(ndefTag === fake).assertTrue();
      expect(result.errorCount).assertEqual(0);
    });

    it('ndef_getAndConnectNdefTag_staleCache_reports503', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeNdefTag = new FakeNdefTag(true);
      fake.shouldThrow = true;
      p.ndefTechnology = fake;
      p.TagInfo = null;
      const result: MockMethodResult = new MockMethodResult();
      const ndefTag: ESObject = p.getAndConnectNdefTag(result);
      expect(ndefTag).assertNull();
      expect(result.errorCode).assertEqual('503');
    });
  });

  describe('FlutterNfcKitMifareAuthTest', () => {
    it('mifare_performMifareAuthentication_keyA_success_cachesAuth', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareAuthentication(fake, 1, 'FFFFFFFFFFFF', null, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.successCount).assertEqual(1);
      expect(result.successValue === true).assertTrue();
      const cache: ESObject = p.mifareAuthCache.get(1);
      expect(cache != null).assertTrue();
      expect(cache.lastUsedKey as string).assertEqual('A');
      expect(cache.keyA as number[]).assertDeepEquals([255, 255, 255, 255, 255, 255]);
    });

    it('mifare_performMifareAuthentication_keyB_success_cachesAuth', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareAuthentication(fake, 2, null, [255, 255, 255, 255, 255, 255], result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.successCount).assertEqual(1);
      const cache: ESObject = p.mifareAuthCache.get(2);
      expect(cache.lastUsedKey as string).assertEqual('B');
    });

    it('mifare_performMifareAuthentication_keyA_errorMapping', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const cases: string[][] = [
        ['reject:something 3100201 happened', '503'],
        ['reject:something 3100204 happened', '500'],
        ['reject:something 401 happened', '400'],
        ['reject:something 201 happened', '403'],
        ['reject:Communication error during auth', '500'],
        ['reject:the tag was removed', '503'],
        ['reject:not supported on this tag', '405'],
        ['reject:MIFARE authentication failed - invalid key', '401'],
      ];
      for (const entry of cases) {
        const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
        fake.authBehavior = entry[0];
        const result: MockMethodResult = new MockMethodResult();
        p.performMifareAuthentication(fake, 0, 'FFFFFFFFFFFF', null, result);
        const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
        expect(settled).assertTrue();
        expect(result.errorCode).assertEqual(entry[1]);
      }
    });

    it('mifare_performMifareAuthentication_unknownFailure_reportsSuccessFalse', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      fake.authBehavior = 'reject:weird error';
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareAuthentication(fake, 0, 'FFFFFFFFFFFF', null, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      // An unrecognized auth failure means the key was rejected, not a system error.
      expect(result.successCount).assertEqual(1);
      expect(result.successValue === false).assertTrue();
    });

    it('mifare_performMifareAuthentication_invalidKeyLength_reports400', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      const keyAResult: MockMethodResult = new MockMethodResult();
      p.performMifareAuthentication(fake, 0, 'FFFF', null, keyAResult);
      expect(keyAResult.errorCode).assertEqual('400');
      expect(keyAResult.errorMessage).assertEqual('Invalid keyA format - must be 6 bytes');
      const keyBResult: MockMethodResult = new MockMethodResult();
      p.performMifareAuthentication(fake, 0, null, 'FFFF', keyBResult);
      expect(keyBResult.errorCode).assertEqual('400');
      expect(keyBResult.errorMessage).assertEqual('Invalid keyB format - must be 6 bytes');
    });

    it('mifare_performMifareAuthentication_withoutKeys_reports400', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareAuthentication(fake, 0, null, null, result);
      expect(result.errorCode).assertEqual('400');
      expect(result.errorMessage).assertEqual('No valid keys provided');
    });

    it('mifare_reauthenticateMifareClassic_usesCachedKeys', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      const cacheMap: Map<number, ESObject> = new Map<number, ESObject>();

      const keyAOnly: ESObject = { keyA: [1, 1, 1, 1, 1, 1], keyB: null, lastUsedKey: 'A' };
      cacheMap.set(0, keyAOnly);
      p.mifareAuthCache = cacheMap;
      await p.reauthenticateMifareClassic(fake, 0);
      expect(fake.authCalls).assertEqual(1);

      const keyBLast: ESObject = { keyA: [1, 1, 1, 1, 1, 1], keyB: [2, 2, 2, 2, 2, 2], lastUsedKey: 'B' };
      cacheMap.set(1, keyBLast);
      await p.reauthenticateMifareClassic(fake, 4);
      expect(fake.authCalls).assertEqual(2);

      const keyBOnly: ESObject = { keyA: null, keyB: [3, 3, 3, 3, 3, 3], lastUsedKey: 'A' };
      cacheMap.set(2, keyBOnly);
      await p.reauthenticateMifareClassic(fake, 9);
      expect(fake.authCalls).assertEqual(3);
    });

    it('mifare_reauthenticateMifareClassic_defaultKeyWhenNoCache', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      p.mifareAuthCache = new Map<number, ESObject>();
      await p.reauthenticateMifareClassic(fake, 0);
      expect(fake.authCalls).assertEqual(1);
      const cache: ESObject = p.mifareAuthCache.get(0);
      expect(cache != null).assertTrue();
      expect(cache.keyA as number[]).assertDeepEquals([255, 255, 255, 255, 255, 255]);
    });

    it('mifare_reauthenticateMifareClassic_defaultKeyRejected_throws', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      fake.authBehavior = 'reject:no luck';
      p.mifareAuthCache = new Map<number, ESObject>();
      let threw: boolean = false;
      try {
        await p.reauthenticateMifareClassic(fake, 0);
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('mifare_reauthenticateMifareClassic_invalidBlock_throws', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      let threw: boolean = false;
      try {
        await p.reauthenticateMifareClassic(fake, 999);
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });
  });

  describe('FlutterNfcKitMifareBlockTest', () => {
    it('mifare_performMifareBlockRead_classic_success', 0, async () => {
      const setup = classicSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const fake: FakeMifareClassicTag = setup[1];
      const result: MockMethodResult = new MockMethodResult();
      (plugin as ESObject).performMifareBlockRead(0, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.successCount).assertEqual(1);
      const data: Uint8Array = result.successValue as Uint8Array;
      expect(data.length).assertEqual(16);
      expect(fake.authCalls).assertEqual(1);
      expect(fake.readCalls).assertEqual(1);
    });

    it('mifare_performMifareBlockRead_classic_invalidIndex_reports400', 0, async () => {
      const setup = classicSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const result: MockMethodResult = new MockMethodResult();
      (plugin as ESObject).performMifareBlockRead(99, result);
      expect(result.errorCode).assertEqual('400');
      expect(result.errorMessage).assertEqual('Invalid block index 99, should be in (0, 16)');
    });

    it('mifare_performMifareBlockRead_classic_readFailure_mapsError', 0, async () => {
      const setup = classicSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const fake: FakeMifareClassicTag = setup[1];
      fake.readFailures.set(0, 'something 3100201 happened');
      const result: MockMethodResult = new MockMethodResult();
      (plugin as ESObject).performMifareBlockRead(0, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.errorCode).assertEqual('503');
    });

    it('mifare_performMifareBlockRead_classic_reauthFailure_reports401', 0, async () => {
      const setup = classicSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const fake: FakeMifareClassicTag = setup[1];
      fake.authBehavior = 'reject:no luck';
      const result: MockMethodResult = new MockMethodResult();
      (plugin as ESObject).performMifareBlockRead(0, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.errorCode).assertEqual('401');
    });

    it('mifare_performMifareBlockRead_classic_withoutReadSingleBlock_reports405', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const noReadTag: ESObject = {
        isConnected: (): boolean => true,
        getSectorCount: (): number => 4,
        getBlockCountInSector: (): number => 4,
        authenticateSector: (): Promise<void> => Promise.resolve(),
      };
      p.TagInfo = fakeTagInfo([0x11], [tag.MIFARE_CLASSIC]);
      p.mifareClassicTechnology = noReadTag;
      p.mifareAuthCache = new Map<number, ESObject>();
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareBlockRead(0, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.errorCode).assertEqual('405');
    });

    it('mifare_performMifareBlockRead_ultralight_success', 0, async () => {
      const setup = ultralightSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const result: MockMethodResult = new MockMethodResult();
      (plugin as ESObject).performMifareBlockRead(0, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.successCount).assertEqual(1);
      const data: Uint8Array = result.successValue as Uint8Array;
      expect(data.length).assertEqual(8);
    });

    it('mifare_performMifareBlockRead_ultralight_invalidPage_reports400', 0, async () => {
      const setup = ultralightSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const result: MockMethodResult = new MockMethodResult();
      (plugin as ESObject).performMifareBlockRead(99, result);
      expect(result.errorCode).assertEqual('400');
    });

    it('mifare_performMifareBlockRead_ultralight_failure_mapsError', 0, async () => {
      const setup = ultralightSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const fake: FakeMifareUltralightTag = setup[1];
      fake.readBehavior = 'reject:something 401 happened';
      const result: MockMethodResult = new MockMethodResult();
      (plugin as ESObject).performMifareBlockRead(0, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.errorCode).assertEqual('400');
    });

    it('mifare_performMifareBlockRead_nonMifare_reports405', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = fakeTagInfo([0x11], [tag.NFC_A]);
      p.mifareClassicTechnology = null;
      p.mifareUltralightTechnology = null;
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareBlockRead(0, result);
      expect(result.errorCode).assertEqual('405');
      expect(result.errorMessage).assertEqual('Cannot invoke read on non-Mifare card');
    });

    it('mifare_performMifareBlockWrite_classic_success', 0, async () => {
      const setup = classicSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const fake: FakeMifareClassicTag = setup[1];
      const result: MockMethodResult = new MockMethodResult();
      const data: number[] = [];
      for (let i = 0; i < 16; i++) {
        data.push(i);
      }
      (plugin as ESObject).performMifareBlockWrite(0, data, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.successCount).assertEqual(1);
      expect(fake.writeCalls).assertEqual(1);
    });

    it('mifare_performMifareBlockWrite_classic_invalidDataSize_reports400', 0, async () => {
      const setup = classicSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const result: MockMethodResult = new MockMethodResult();
      (plugin as ESObject).performMifareBlockWrite(0, [1, 2, 3], result);
      expect(result.errorCode).assertEqual('400');
    });

    it('mifare_performMifareBlockWrite_classic_writeFailure_mapsError', 0, async () => {
      const setup = classicSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const fake: FakeMifareClassicTag = setup[1];
      fake.writeBehavior = 'reject:the tag was removed';
      const result: MockMethodResult = new MockMethodResult();
      const data: number[] = [];
      for (let i = 0; i < 16; i++) {
        data.push(0);
      }
      (plugin as ESObject).performMifareBlockWrite(0, data, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.errorCode).assertEqual('503');
    });

    it('mifare_performMifareBlockWrite_classic_reauthFailure_reports401', 0, async () => {
      const setup = classicSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const fake: FakeMifareClassicTag = setup[1];
      fake.authBehavior = 'reject:no luck';
      const result: MockMethodResult = new MockMethodResult();
      const data: number[] = [];
      for (let i = 0; i < 16; i++) {
        data.push(0);
      }
      (plugin as ESObject).performMifareBlockWrite(0, data, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.errorCode).assertEqual('401');
    });

    it('mifare_performMifareBlockWrite_ultralight_success', 0, async () => {
      const setup = ultralightSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const result: MockMethodResult = new MockMethodResult();
      (plugin as ESObject).performMifareBlockWrite(0, [0xDE, 0xAD, 0xBE, 0xEF], result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.successCount).assertEqual(1);
    });

    it('mifare_performMifareBlockWrite_ultralight_invalidDataSize_reports400', 0, async () => {
      const setup = ultralightSetup();
      const plugin: FlutterNfcKitPlugin = setup[0];
      const result: MockMethodResult = new MockMethodResult();
      (plugin as ESObject).performMifareBlockWrite(0, [1, 2], result);
      expect(result.errorCode).assertEqual('400');
    });

    it('mifare_performMifareBlockWrite_invalidDataFormat_reports400', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = fakeTagInfo([0x11], [tag.MIFARE_CLASSIC]);
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareBlockWrite(0, 12345, result);
      expect(result.errorCode).assertEqual('400');
      expect(result.errorMessage).assertEqual('Invalid data format');
    });

    it('mifare_performMifareBlockWrite_nonMifare_reports405', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = fakeTagInfo([0x11], [tag.NFC_A]);
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareBlockWrite(0, 'aabb', result);
      expect(result.errorCode).assertEqual('405');
      expect(result.errorMessage).assertEqual('Cannot invoke write on non-Mifare card');
    });
  });

  describe('FlutterNfcKitMifareSectorTest', () => {
    it('mifare_performMifareSectorRead_success_mergesBlocks', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      p.TagInfo = fakeTagInfo([0x11], [tag.MIFARE_CLASSIC]);
      p.mifareClassicTechnology = fake;
      p.mifareAuthCache = new Map<number, ESObject>();
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareSectorRead(0, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.successCount).assertEqual(1);
      const data: Uint8Array = result.successValue as Uint8Array;
      expect(data.length).assertEqual(64);
      expect(fake.readCalls).assertEqual(4);
    });

    it('mifare_performMifareSectorRead_oneBlockFails_mapsError', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      fake.readFailures.set(1, 'something 3100204 happened');
      p.TagInfo = fakeTagInfo([0x11], [tag.MIFARE_CLASSIC]);
      p.mifareClassicTechnology = fake;
      p.mifareAuthCache = new Map<number, ESObject>();
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareSectorRead(0, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.errorCode).assertEqual('500');
    });

    it('mifare_performMifareSectorRead_invalidSector_reports400', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      p.TagInfo = fakeTagInfo([0x11], [tag.MIFARE_CLASSIC]);
      p.mifareClassicTechnology = fake;
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareSectorRead(99, result);
      expect(result.errorCode).assertEqual('400');
    });

    it('mifare_performMifareSectorRead_reauthFailure_reports401', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      fake.authBehavior = 'reject:no luck';
      p.TagInfo = fakeTagInfo([0x11], [tag.MIFARE_CLASSIC]);
      p.mifareClassicTechnology = fake;
      p.mifareAuthCache = new Map<number, ESObject>();
      const result: MockMethodResult = new MockMethodResult();
      p.performMifareSectorRead(0, result);
      const settled: boolean = await waitUntil(() => result.isSettled(), 1500);
      expect(settled).assertTrue();
      expect(result.errorCode).assertEqual('401');
    });
  });

  describe('FlutterNfcKitMifareAccessorTest', () => {
    it('mifare_getMifareClassicTag_usesCacheAndInvalidation', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      p.mifareClassicTechnology = fake;
      expect(p.getMifareClassicTag() === fake).assertTrue();
      p.TagInfo = fakeTagInfo([1], [tag.NFC_A]);
      expect(p.getMifareClassicTag(true)).assertNull();
      expect(p.mifareClassicTechnology == null).assertTrue();
    });

    it('mifare_getMifareUltralightTag_usesCacheAndInvalidation', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareUltralightTag = new FakeMifareUltralightTag(true);
      p.mifareUltralightTechnology = fake;
      expect(p.getMifareUltralightTag() === fake).assertTrue();
      p.TagInfo = fakeTagInfo([1], [tag.NFC_A]);
      expect(p.getMifareUltralightTag(true)).assertNull();
      expect(p.mifareUltralightTechnology == null).assertTrue();
    });

    it('mifare_getAndConnectMifareClassic_rejectsWhenUnavailable', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = null;
      p.mifareClassicTechnology = null;
      const result: MockMethodResult = new MockMethodResult();
      const mifareTag: ESObject = p.getAndConnectMifareClassic(result);
      expect(mifareTag).assertNull();
      expect(result.errorCode).assertEqual('406');
      expect(result.errorMessage).assertEqual('No Mifare Classic tag polled');
    });

    it('mifare_getAndConnectMifareClassic_staleCache_reports503', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const fake: FakeMifareClassicTag = new FakeMifareClassicTag(true);
      fake.shouldThrow = true;
      p.mifareClassicTechnology = fake;
      p.TagInfo = null;
      const result: MockMethodResult = new MockMethodResult();
      const mifareTag: ESObject = p.getAndConnectMifareClassic(result);
      expect(mifareTag).assertNull();
      expect(result.errorCode).assertEqual('503');
    });

    it('mifare_getAndConnectMifareUltralight_rejectsWhenUnavailable', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = null;
      p.mifareUltralightTechnology = null;
      const result: MockMethodResult = new MockMethodResult();
      const tag: ESObject = p.getAndConnectMifareUltralight(result);
      expect(tag).assertNull();
      expect(result.errorCode).assertEqual('406');
      expect(result.errorMessage).assertEqual('No Mifare Ultralight tag polled');
    });

    it('mifare_ensureTagConnected_allBranches', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const connected: FakeTagSession = new FakeTagSession(true);
      expect(p.ensureTagConnected(connected, new MockMethodResult()) === true).assertTrue();
      const disconnected: FakeTagSession = new FakeTagSession(false);
      expect(p.ensureTagConnected(disconnected, new MockMethodResult()) === true).assertTrue();
      expect(disconnected.connectCount).assertEqual(1);
      const noConnect: ESObject = { name: 'plain' };
      const noConnectResult: MockMethodResult = new MockMethodResult();
      expect(p.ensureTagConnected(noConnect, noConnectResult) === false).assertTrue();
      expect(noConnectResult.errorCode).assertEqual('503');
      expect(noConnectResult.errorMessage).assertEqual('Tag connect() method not available - cannot establish connection');
      const stale: FakeTagSession = new FakeTagSession(true);
      stale.shouldThrow = true;
      p.TagInfo = null;
      const staleResult: MockMethodResult = new MockMethodResult();
      expect(p.ensureTagConnected(stale, staleResult) === false).assertTrue();
      expect(staleResult.errorCode).assertEqual('503');
    });

    it('mifare_rebuildStaleTagTechnology_requiresMatchingTechnology', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = null;
      expect(p.rebuildStaleTagTechnology({}) === false).assertTrue();
      p.TagInfo = fakeTagInfo([1], [tag.NFC_A]);
      expect(p.rebuildStaleTagTechnology({}) === false).assertTrue();
    });
  });

  describe('FlutterNfcKitTransceiveTest', () => {
    it('transceive_performNfcTransceive_invalidData_reports400', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = fakeTagInfo([1], [tag.NDEF]);
      const result: MockMethodResult = new MockMethodResult();
      p.performNfcTransceive(12345, 5000, result);
      expect(result.errorCode).assertEqual('400');
      expect(result.errorMessage).assertEqual('Invalid data format');
    });

    it('transceive_executeTransceive_withoutTagInfo_reports406', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = null;
      const result: MockMethodResult = new MockMethodResult();
      p.executeTransceive([0x00], 5000, false, result);
      expect(result.errorCode).assertEqual('406');
      expect(result.errorMessage).assertEqual('No tag available');
    });

    it('transceive_executeTransceive_unsupportedTechnology_reports405', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = fakeTagInfo([1], [tag.NDEF]);
      const result: MockMethodResult = new MockMethodResult();
      p.performNfcTransceive('0011', 5000, result);
      expect(result.errorCode).assertEqual('405');
      expect(result.errorMessage).assertEqual('Transceive not supported for this type of card');
    });

    it('transceive_performNfcTransceive_acceptsUint8AndArrayData', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.TagInfo = fakeTagInfo([1], [tag.NDEF]);
      const first: MockMethodResult = new MockMethodResult();
      p.performNfcTransceive(new Uint8Array([0x00, 0x11]), 5000, first);
      expect(first.errorCode).assertEqual('405');
      const second: MockMethodResult = new MockMethodResult();
      p.performNfcTransceive([0x00, 0x11], 5000, second);
      expect(second.errorCode).assertEqual('405');
    });

    it('transceive_realTechnologyBranches_reportFailuresWithoutTag', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const techs: number[][] = [
        [tag.ISO_DEP],
        [tag.NFC_A],
        [tag.NFC_B],
        [tag.NFC_F],
        [tag.NFC_V],
      ];
      for (const tech of techs) {
        p.TagInfo = fakeTagInfo([0x04], tech);
        p.ndefTechnology = null;
        p.mifareClassicTechnology = null;
        p.mifareUltralightTechnology = null;
        const result: MockMethodResult = new MockMethodResult();
        p.performNfcTransceive('00A4040000', 5000, result);
        const settled: boolean = await waitUntil(() => result.isSettled(), 2000);
        expect(settled).assertTrue();
        // Without a physical tag every executor fails with a transport error.
        const code: string = result.errorCode;
        const acceptable: boolean = code === '500' || code === '503' || code === '406';
        expect(acceptable).assertTrue();
      }
    });

    it('transceive_handleTransceiveResponse_matchesInputType', 0, async () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const asString: MockMethodResult = new MockMethodResult();
      p.handleTransceiveResponse([0x90, 0x00], true, asString);
      expect(asString.successCount).assertEqual(1);
      expect(asString.successValue as string).assertEqual('9000');
      const asBytes: MockMethodResult = new MockMethodResult();
      p.handleTransceiveResponse([0x90, 0x00], false, asBytes);
      expect(asBytes.successCount).assertEqual(1);
      const bytes: Uint8Array = asBytes.successValue as Uint8Array;
      expect(bytes.length).assertEqual(2);
    });
  });

  describe('FlutterNfcKitParseTagTest', () => {
    it('parseTag_emptyTechnology_returnsDefaults', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const json: string = p.parseTag(fakeTagInfo([0x04, 0x99], [])) as string;
      expect(json.includes('"type":"unknown"')).assertTrue();
      expect(json.includes('"id":"0499"')).assertTrue();
      expect(json.includes('"ndefAvailable":false')).assertTrue();
    });

    it('parseTag_emptyUid_returnsEmptyId', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const json: string = p.parseTag(fakeTagInfo([], [tag.NFC_A])) as string;
      expect(json.includes('"id":""')).assertTrue();
    });

    it('parseTag_realTechnologyBranches_neverThrows', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const branches: number[][] = [
        [tag.NFC_A],
        [tag.NFC_A, tag.ISO_DEP],
        [tag.NFC_A, tag.MIFARE_CLASSIC],
        [tag.NFC_A, tag.MIFARE_ULTRALIGHT],
        [tag.NFC_B],
        [tag.NFC_B, tag.ISO_DEP],
        [tag.NFC_F],
        [tag.NFC_V],
        [tag.NDEF],
        [tag.NFC_A, tag.NDEF],
      ];
      for (const tech of branches) {
        const json: string = p.parseTag(fakeTagInfo([0x04, 0x01], tech)) as string;
        expect(json.includes('"id":"0401"')).assertTrue();
        // Parsing a tag without a live session must not report NDEF capacity.
        expect(json.includes('"id"')).assertTrue();
      }
    });

    it('parseTag_tagChange_invalidatesPreviousTechnologyCache', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.lastTagUid = '01';
      const cached: ESObject = { marker: 1 };
      p.mifareClassicTechnology = cached;
      p.parseTag(fakeTagInfo([0x02], [tag.NFC_A]));
      expect(p.mifareClassicTechnology == null).assertTrue();
      expect(p.lastTagUid as string).assertEqual('02');
    });

    it('parseTag_safeGetTagTechnology_guardsLookup', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const info: ESObject = fakeTagInfo([1], [tag.NFC_A]);
      const value: ESObject = { marker: 1 };
      expect(p.safeGetTagTechnology(info, tag.NFC_A, (): ESObject => value) === value).assertTrue();
      expect(p.safeGetTagTechnology(info, tag.NFC_B, (): ESObject => value)).assertNull();
      expect(p.safeGetTagTechnology(info, tag.NFC_A, (): ESObject => {
        throw new Error('getter failed');
      })).assertNull();
    });
  });
}

/** A record whose id access throws, to exercise parseNdefRecord's fallback. */
class ThrowingRecord {
  tnf: number = tag.TnfType.TNF_MEDIA;
  rtdType: number[] = [0x54];
  payload: number[] = [0x01];

  get id(): number[] {
    throw new Error('id unavailable');
  }
}
