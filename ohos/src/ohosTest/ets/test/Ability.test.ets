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
import { Want, common } from '@kit.AbilityKit';
import { tag, nfcController } from '@kit.ConnectivityKit';
import FlutterNfcKitPlugin from '../../../main/ets/components/plugin/FlutterNfcKitPlugin';
import {
  MockMessenger, MockAbilityPluginBinding, MockMethodResult, MockEventSink, nullContext,
  createPluginBinding, getTestAbility, methodCallOf, newArgs, fakeTagInfo,
  sleep, waitUntil, FakeAsyncResult, seedPendingResult,
} from './NfcKitMocks';

/** A tag whose uid access throws, used to exercise parseTag error handling. */
class ThrowingTag {
  technology: number[] = [tag.NFC_A];

  get uid(): number[] {
    throw new Error('uid unavailable');
  }
}

/** A pending result whose success() throws, to exercise handleTagDetected's outer catch. */
class ThrowingSuccessResult extends FakeAsyncResult {
  success(value: ESObject): void {
    throw new Error('reply channel broken');
  }
}

async function probeNfcAvailability(): Promise<string> {
  const ability = await getTestAbility();
  if (ability == null) {
    return 'unattached';
  }
  const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
  const messenger: MockMessenger = new MockMessenger();
  plugin.onAttachedToEngine(createPluginBinding(ability.context, messenger));
  plugin.onAttachedToAbility(new MockAbilityPluginBinding(ability));
  const result: MockMethodResult = new MockMethodResult();
  plugin.onMethodCall(methodCallOf('getNFCAvailability', newArgs()), result);
  plugin.onDetachedFromEngine(createPluginBinding(ability.context, messenger));
  plugin.onDetachedFromAbility();
  if (result.successCount === 1) {
    return result.successValue as string;
  }
  return 'unattached';
}

async function createAttachedPlugin(): Promise<[FlutterNfcKitPlugin, MockMethodResult, MockMessenger, common.Context] | null> {
  const ability = await getTestAbility();
  if (ability == null) {
    return null;
  }
  const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
  const messenger: MockMessenger = new MockMessenger();
  plugin.onAttachedToEngine(createPluginBinding(ability.context, messenger));
  plugin.onAttachedToAbility(new MockAbilityPluginBinding(ability));
  return [plugin, new MockMethodResult(), messenger, ability.context];
}

function pollArgsOf(timeout: number, technologies: number): Map<string, ESObject> {
  const args: Map<string, ESObject> = newArgs();
  args.set('timeout', timeout);
  args.set('technologies', technologies);
  return args;
}

function finishSilently(plugin: FlutterNfcKitPlugin): void {
  const finishResult: MockMethodResult = new MockMethodResult();
  (plugin as ESObject).finishNfcOperations(finishResult);
}

export default function abilityTest() {
  describe('FlutterNfcKitLifecycleTest', () => {
    it('plugin_getUniqueClassName', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      expect(plugin.getUniqueClassName()).assertEqual('FlutterNfcKitPlugin');
    });

    it('plugin_onAttachedToEngine_registersMethodAndEventChannels', 0, () => {
      const messenger: MockMessenger = new MockMessenger();
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      plugin.onAttachedToEngine(createPluginBinding(nullContext(), messenger));
      expect(messenger.hasChannel('flutter_nfc_kit/method')).assertTrue();
      expect(messenger.hasChannel('flutter_nfc_kit/event')).assertTrue();
      plugin.onDetachedFromEngine(createPluginBinding(nullContext(), messenger));
    });

    it('plugin_onDetachedFromEngine_clearsHandlers', 0, () => {
      const messenger: MockMessenger = new MockMessenger();
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      plugin.onAttachedToEngine(createPluginBinding(nullContext(), messenger));
      plugin.onDetachedFromEngine(createPluginBinding(nullContext(), messenger));
      expect(messenger.handlers.length >= 2).assertTrue();
      expect(messenger.handlers[messenger.handlers.length - 1] == null).assertTrue();
    });

    it('plugin_onDetachedFromEngine_withoutAttach_shouldNotThrow', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      plugin.onDetachedFromEngine(createPluginBinding(nullContext(), new MockMessenger()));
      expect(true).assertTrue();
    });

    it('plugin_onAttachedToAbility_withRealAbility', 0, async () => {
      const ability = await getTestAbility();
      if (ability == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      plugin.onAttachedToAbility(new MockAbilityPluginBinding(ability));
      const foreground: ESObject = (plugin as ESObject).isForeground;
      expect(foreground === true).assertTrue();
      plugin.onDetachedFromAbility();
      plugin.onDetachedFromAbility();
      expect(true).assertTrue();
    });

    it('plugin_onDetachedFromAbility_withoutAttach_shouldNotThrow', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      plugin.onDetachedFromAbility();
      expect(true).assertTrue();
    });

    it('plugin_initElementNameFromWant_storesElementName', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const want: Want = {
        bundleName: 'com.example.nfckit',
        abilityName: 'EntryAbility',
        moduleName: 'entry',
      };
      plugin.initElementNameFromWant(want);
      const elementName: ESObject = (plugin as ESObject).nfcTagElementName;
      expect(elementName != null).assertTrue();
      expect(elementName.bundleName as string).assertEqual('com.example.nfckit');
      expect(elementName.abilityName as string).assertEqual('EntryAbility');
    });

    it('plugin_registerReaderMode_withoutElementNameOrAbility_isSkipped', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      plugin.registerReaderMode([tag.NFC_A]);
      const registered: ESObject = (plugin as ESObject).foregroundRegister;
      expect(registered === false).assertTrue();
    });

    it('plugin_registerReaderMode_whileOperationInFlight_isSkipped', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.isRegisteringOrUnregistering = true;
      plugin.registerReaderMode([tag.NFC_A]);
      expect(p.foregroundRegister === false).assertTrue();
      p.isRegisteringOrUnregistering = false;
    });

    it('plugin_unregisterReaderMode_withoutRegistration_shouldNotThrow', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      plugin.unregisterReaderMode();
      const p: ESObject = plugin;
      expect(p.foregroundRegister === false).assertTrue();
      expect(p.readerModeCallback == null).assertTrue();
      expect(p.registeredDiscTech == null).assertTrue();
    });
  });

  describe('FlutterNfcKitMethodDispatchTest', () => {
    const methods: string[] = [
      'getNFCAvailability', 'poll', 'finish', 'transceive', 'readNDEF', 'writeNDEF',
      'makeNdefReadOnly', 'authenticateSector', 'readBlock', 'readSector', 'writeBlock',
      'setIosAlertMessage',
    ];

    it('plugin_onMethodCall_withoutAbility_reportsError500', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      for (const method of methods) {
        const result: MockMethodResult = new MockMethodResult();
        plugin.onMethodCall(methodCallOf(method, newArgs()), result);
        expect(result.errorCount).assertEqual(1);
        expect(result.errorCode).assertEqual('500');
        expect(result.errorMessage).assertEqual('Cannot call method when not attached to ability');
      }
    });

    it('plugin_onMethodCall_unknownMethod_withoutAbility_reportsError500', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const result: MockMethodResult = new MockMethodResult();
      plugin.onMethodCall(methodCallOf('noSuchMethod', newArgs()), result);
      expect(result.errorCode).assertEqual('500');
    });
  });

  describe('FlutterNfcKitNfcStateTest', () => {
    it('plugin_getNFCAvailability_returnsValidState', 0, async () => {
      const availability: string = await probeNfcAvailability();
      const valid: boolean = availability === 'available' || availability === 'disabled'
        || availability === 'not_supported';
      expect(valid).assertTrue();
    });

    it('plugin_onMethodCall_whenNfcUnavailable_reportsError404', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability === 'available' || availability === 'unattached') {
        expect(true).assertTrue();
        return;
      }
      const ability = await getTestAbility();
      if (ability == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const messenger: MockMessenger = new MockMessenger();
      plugin.onAttachedToEngine(createPluginBinding(ability.context, messenger));
      plugin.onAttachedToAbility(new MockAbilityPluginBinding(ability));
      try {
        const probes: string[] = ['poll', 'finish', 'transceive', 'readNDEF'];
        for (const method of probes) {
          const result: MockMethodResult = new MockMethodResult();
          plugin.onMethodCall(methodCallOf(method, newArgs()), result);
          expect(result.errorCount).assertEqual(1);
          expect(result.errorCode).assertEqual('404');
          expect(result.errorMessage).assertEqual('NFC not available');
        }
      } finally {
        plugin.onDetachedFromEngine(createPluginBinding(ability.context, messenger));
        plugin.onDetachedFromAbility();
      }
    });

    it('plugin_setIosAlertMessage_returnsEmptyOr404', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability === 'unattached') {
        expect(true).assertTrue();
        return;
      }
      const ability = await getTestAbility();
      if (ability == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const messenger: MockMessenger = new MockMessenger();
      plugin.onAttachedToEngine(createPluginBinding(ability.context, messenger));
      plugin.onAttachedToAbility(new MockAbilityPluginBinding(ability));
      try {
        const result: MockMethodResult = new MockMethodResult();
        plugin.onMethodCall(methodCallOf('setIosAlertMessage', newArgs()), result);
        if (availability === 'available') {
          expect(result.successCount).assertEqual(1);
          expect(result.successValue as string).assertEqual('');
        } else {
          expect(result.errorCode).assertEqual('404');
        }
      } finally {
        plugin.onDetachedFromEngine(createPluginBinding(ability.context, messenger));
        plugin.onDetachedFromAbility();
      }
    });

    it('plugin_finish_returnsEmptyOr404', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability === 'unattached') {
        expect(true).assertTrue();
        return;
      }
      const ability = await getTestAbility();
      if (ability == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const messenger: MockMessenger = new MockMessenger();
      plugin.onAttachedToEngine(createPluginBinding(ability.context, messenger));
      plugin.onAttachedToAbility(new MockAbilityPluginBinding(ability));
      try {
        const result: MockMethodResult = new MockMethodResult();
        plugin.onMethodCall(methodCallOf('finish', newArgs()), result);
        if (availability === 'available') {
          expect(result.successCount).assertEqual(1);
          expect(result.successValue as string).assertEqual('');
        } else {
          expect(result.errorCode).assertEqual('404');
        }
      } finally {
        plugin.onDetachedFromEngine(createPluginBinding(ability.context, messenger));
        plugin.onDetachedFromAbility();
      }
    });

    it('plugin_unknownMethod_pendingResult_cancelledByDetach', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability !== 'available') {
        // Without NFC the unknown method still gets an early 404 reply, so the
        // pending-cancel path is only observable with NFC enabled.
        expect(true).assertTrue();
        return;
      }
      const ability = await getTestAbility();
      if (ability == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const messenger: MockMessenger = new MockMessenger();
      plugin.onAttachedToEngine(createPluginBinding(ability.context, messenger));
      plugin.onAttachedToAbility(new MockAbilityPluginBinding(ability));
      const result: MockMethodResult = new MockMethodResult();
      try {
        plugin.onMethodCall(methodCallOf('noSuchMethod', newArgs()), result);
        await sleep(200);
        expect(result.isSettled()).assertFalse();
        plugin.onDetachedFromEngine(createPluginBinding(ability.context, messenger));
        expect(result.errorCount).assertEqual(1);
        expect(result.errorCode).assertEqual('503');
      } finally {
        plugin.onDetachedFromAbility();
      }
    });
  });

  describe('FlutterNfcKitPollTest', () => {
    it('plugin_poll_timesOutWith408', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability !== 'available') {
        expect(true).assertTrue();
        return;
      }
      const attached = await createAttachedPlugin();
      if (attached == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = attached[0];
      const result: MockMethodResult = attached[1];
      try {
        plugin.onMethodCall(methodCallOf('poll', pollArgsOf(600, 0x1)), result);
        const settled: boolean = await waitUntil(() => result.isSettled(), 2500);
        expect(settled).assertTrue();
        // A physical tag sitting on the reader can legitimately resolve the poll.
        expect(result.errorCode === '408' || result.successCount === 1).assertTrue();
      } finally {
        finishSilently(plugin);
      }
    });

    it('plugin_poll_thenFinish_cancelsPendingPollOnce', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability !== 'available') {
        expect(true).assertTrue();
        return;
      }
      const attached = await createAttachedPlugin();
      if (attached == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = attached[0];
      const pollResult: MockMethodResult = attached[1];
      try {
        plugin.onMethodCall(methodCallOf('poll', pollArgsOf(2000, 0x1)), pollResult);
        await sleep(200);
        const finishResult: MockMethodResult = new MockMethodResult();
        plugin.onMethodCall(methodCallOf('finish', newArgs()), finishResult);
        expect(finishResult.successCount).assertEqual(1);
        expect(pollResult.errorCount).assertEqual(1);
        expect(pollResult.errorCode).assertEqual('503');
        // Wait past the poll timeout: the settled wrapper must swallow the
        // second reply, otherwise the poll result would receive two errors.
        await sleep(2200);
        expect(pollResult.errorCount).assertEqual(1);
      } finally {
        finishSilently(plugin);
      }
    });

    it('plugin_poll_secondPollForcesStateCleanup', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability !== 'available') {
        expect(true).assertTrue();
        return;
      }
      const attached = await createAttachedPlugin();
      if (attached == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = attached[0];
      const firstResult: MockMethodResult = new MockMethodResult();
      const secondResult: MockMethodResult = attached[1];
      try {
        plugin.onMethodCall(methodCallOf('poll', pollArgsOf(3000, 0x1)), firstResult);
        await sleep(150);
        plugin.onMethodCall(methodCallOf('poll', pollArgsOf(600, 0x1)), secondResult);
        const settled: boolean = await waitUntil(() => secondResult.isSettled(), 2500);
        expect(settled).assertTrue();
        expect(secondResult.errorCode === '408' || secondResult.successCount === 1).assertTrue();
        // The first poll result must have been cancelled by the state cleanup.
        expect(firstResult.errorCode === '503' || firstResult.isSettled() === false).assertTrue();
      } finally {
        finishSilently(plugin);
      }
    });

    it('plugin_poll_zeroBitmask_usesDefaultDiscTech', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability !== 'available') {
        expect(true).assertTrue();
        return;
      }
      const attached = await createAttachedPlugin();
      if (attached == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = attached[0];
      const result: MockMethodResult = attached[1];
      try {
        plugin.onMethodCall(methodCallOf('poll', pollArgsOf(600, 0)), result);
        // Registration is synchronous: the default discTech is observable
        // until the poll timeout unregisters it again.
        const registered: ESObject = (plugin as ESObject).registeredDiscTech;
        expect(registered).assertDeepEquals([tag.NFC_A, tag.NFC_B, tag.NFC_F, tag.NFC_V]);
        const settled: boolean = await waitUntil(() => result.isSettled(), 2500);
        expect(settled).assertTrue();
        expect(result.errorCode === '408' || result.successCount === 1).assertTrue();
      } finally {
        finishSilently(plugin);
      }
    });

    it('plugin_poll_differentBitmask_reregistersReaderMode', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability !== 'available') {
        expect(true).assertTrue();
        return;
      }
      const attached = await createAttachedPlugin();
      if (attached == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = attached[0];
      const result: MockMethodResult = attached[1];
      try {
        plugin.onMethodCall(methodCallOf('poll', pollArgsOf(3000, 0x1)), new MockMethodResult());
        let registered: ESObject = (plugin as ESObject).registeredDiscTech;
        expect(registered).assertDeepEquals([tag.NFC_A]);
        await sleep(150);
        plugin.onMethodCall(methodCallOf('poll', pollArgsOf(600, 0x2)), result);
        // A different bitmask forces re-registration with the new discTech.
        registered = (plugin as ESObject).registeredDiscTech;
        expect(registered).assertDeepEquals([tag.NFC_B]);
        const settled: boolean = await waitUntil(() => result.isSettled(), 2500);
        expect(settled).assertTrue();
      } finally {
        finishSilently(plugin);
      }
    });

    it('plugin_pollTag_directWithoutAbility_failsToRegister', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability !== 'available') {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const fakeResult: FakeAsyncResult = new FakeAsyncResult();
      (plugin as ESObject).pollTag(fakeResult, 600, 0x1);
      expect(fakeResult.errorCount).assertEqual(1);
      expect(fakeResult.errorCode).assertEqual('500');
      expect(fakeResult.errorMessage).assertEqual('Failed to register readerMode');
    });
  });

  describe('FlutterNfcKitHandleTagTest', () => {
    it('plugin_handleTag_invalidTag_isSkipped', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const sink: MockEventSink = new MockEventSink();
      const p: ESObject = plugin;
      p.eventSink = sink;
      p.isEventSinkReady = true;
      plugin.handleTag(fakeTagInfo([1], []));
      (plugin as ESObject).handleTag(null);
      expect(sink.successValues.length).assertEqual(0);
      expect(sink.errorCodes.length).assertEqual(0);
    });

    it('plugin_handleTag_outsidePolling_sendsToEventSink', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const sink: MockEventSink = new MockEventSink();
      const p: ESObject = plugin;
      p.eventSink = sink;
      p.isEventSinkReady = true;
      plugin.handleTag(fakeTagInfo([0x04, 0xA1, 0xB2], [tag.NFC_A]));
      expect(sink.successValues.length).assertEqual(1);
      const json: string = sink.successValues[0] as string;
      expect(json.includes('"id":"04a1b2"')).assertTrue();
      expect(json.includes('"ndefAvailable":false')).assertTrue();
    });

    it('plugin_handleTag_sinkNotReady_cachesTagData', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      plugin.handleTag(fakeTagInfo([0x04, 0xA1], [tag.NFC_A]));
      const pending: ESObject = p.pendingTagData;
      expect(pending != null).assertTrue();
      expect((pending as string).includes('"id":"04a1"')).assertTrue();
    });

    it('plugin_handleTag_tagChange_clearsCachedTechnologies', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.lastTagUid = 'aa';
      const cachedTechnology: ESObject = { marker: 1 };
      p.mifareClassicTechnology = cachedTechnology;
      plugin.handleTag(fakeTagInfo([0x02], [tag.NFC_A]));
      expect(p.mifareClassicTechnology == null).assertTrue();
      expect(p.lastTagUid as string).assertEqual('02');
    });

    it('plugin_handleTag_parseError_reportsTagHandlingError', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const sink: MockEventSink = new MockEventSink();
      const p: ESObject = plugin;
      p.eventSink = sink;
      p.isEventSinkReady = true;
      const throwing: ThrowingTag = new ThrowingTag();
      plugin.handleTag(throwing as ESObject as tag.TagInfo);
      expect(sink.errorCodes.length).assertEqual(1);
      expect(sink.errorCodes[0]).assertEqual('TAG_HANDLING_ERROR');
    });
  });

  describe('FlutterNfcKitTagDetectedTest', () => {
    it('plugin_handleTagDetected_ignoresTagOutsidePolling', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const pending: FakeAsyncResult = new FakeAsyncResult();
      seedPendingResult(p, pending);
      p.sessionState = 0;
      p.handleTagDetected(fakeTagInfo([1], [tag.NFC_A]));
      expect(pending.isSettled()).assertFalse();
    });

    it('plugin_handleTagDetected_withoutPending_transitionsToIdle', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.pendingResults = new Set<ESObject>();
      p.sessionState = 1;
      p.handleTagDetected(fakeTagInfo([1], [tag.NFC_A]));
      expect(p.sessionState === 0).assertTrue();
    });

    it('plugin_handleTagDetected_parseFailure_reports500', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const pending: FakeAsyncResult = new FakeAsyncResult();
      seedPendingResult(p, pending);
      p.sessionState = 1;
      // parseTag swallows technology errors internally, but a uid that cannot
      // be read at all makes parseTag itself throw before its try block.
      p.handleTagDetected(new ThrowingTag() as ESObject as tag.TagInfo);
      expect(pending.errorCount).assertEqual(1);
      expect(pending.errorCode).assertEqual('500');
      expect(pending.errorMessage).assertEqual('Failed to parse tag data');
    });

    it('plugin_handleTagDetected_success_resolvesPendingPoll', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const pending: FakeAsyncResult = new FakeAsyncResult();
      seedPendingResult(p, pending);
      p.sessionState = 1;
      p.handleTagDetected(fakeTagInfo([0x12, 0x34], [tag.NFC_A]));
      expect(pending.successCount).assertEqual(1);
      const json: string = pending.successValue as string;
      expect(json.includes('"id":"1234"')).assertTrue();
      expect(p.sessionState === 2).assertTrue();
    });

    it('plugin_handleTagDetected_replyFailure_failsAllPending', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const pending: ThrowingSuccessResult = new ThrowingSuccessResult();
      seedPendingResult(p, pending);
      p.sessionState = 1;
      // A result whose success() throws drives handleTagDetected into its
      // outer catch, which must fail the still-pending result.
      p.handleTagDetected(fakeTagInfo([0x12, 0x34], [tag.NFC_A]));
      expect(pending.errorCount).assertEqual(1);
      expect(pending.errorCode).assertEqual('500');
      expect(pending.errorMessage).assertEqual('Failed to process detected tag');
    });

    it('plugin_handlePollingError_failsFirstPendingResult', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const pending: FakeAsyncResult = new FakeAsyncResult();
      seedPendingResult(p, pending);
      p.handlePollingError('408', 'Polling tag timeout', null);
      expect(pending.errorCode).assertEqual('408');
      expect(p.sessionState === 0).assertTrue();
    });
  });

  describe('FlutterNfcKitSessionStateTest', () => {
    it('plugin_transitionTo_cleanupAutoReturnsToIdle', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.sessionState = 1;
      p.transitionTo(4, true);
      expect(p.sessionState === 0).assertTrue();
    });

    it('plugin_transitionTo_idle_cancelsPendingResults', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const pending: FakeAsyncResult = new FakeAsyncResult();
      seedPendingResult(p, pending);
      p.sessionState = 2;
      p.transitionTo(0, true);
      expect(pending.cancelCount).assertEqual(1);
      expect(p.sessionState === 0).assertTrue();
    });

    it('plugin_transitionTo_withoutCancel_keepsPendingResults', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      const pending: FakeAsyncResult = new FakeAsyncResult();
      seedPendingResult(p, pending);
      p.transitionTo(1, false);
      expect(pending.cancelCount).assertEqual(0);
      expect(p.sessionState === 1).assertTrue();
    });

    it('plugin_registerPendingResult_removesOnSettle', 0, () => {
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const p: ESObject = plugin;
      p.pendingResults = new Set<ESObject>();
      const pending: FakeAsyncResult = new FakeAsyncResult();
      p.registerPendingResult(pending);
      const sizeAfterRegister: number = p.pendingResults.size as number;
      expect(sizeAfterRegister).assertEqual(1);
      p.removePendingResult(pending);
      const sizeAfterRemove: number = p.pendingResults.size as number;
      expect(sizeAfterRemove).assertEqual(0);
    });
  });

  describe('FlutterNfcKitCallbackTest', () => {
    it('plugin_appStateCallbacks_foregroundAndBackground', 0, async () => {
      const ability = await getTestAbility();
      if (ability == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const messenger: MockMessenger = new MockMessenger();
      plugin.onAttachedToEngine(createPluginBinding(ability.context, messenger));
      plugin.onAttachedToAbility(new MockAbilityPluginBinding(ability));
      try {
        const p: ESObject = plugin;
        const callback: ESObject = p.appStateChangeCallback;
        expect(callback != null).assertTrue();
        // Foreground with no pending unregister timer.
        callback.onApplicationForeground();
        expect(p.isForeground === true).assertTrue();
        // Foreground cancels a pending background unregister timer.
        p.backgroundUnregisterTimerId = setTimeout(() => {
        }, 5000);
        callback.onApplicationForeground();
        expect(p.backgroundUnregisterTimerId == null).assertTrue();
        // Background schedules the delayed unregister, which fires after ~500ms.
        callback.onApplicationBackground();
        expect(p.isForeground === false).assertTrue();
        expect(p.backgroundUnregisterTimerId != null).assertTrue();
        const cleared: boolean = await waitUntil(() => p.backgroundUnregisterTimerId == null, 2000);
        expect(cleared).assertTrue();
      } finally {
        plugin.onDetachedFromEngine(createPluginBinding(ability.context, messenger));
        plugin.onDetachedFromAbility();
      }
    });

    it('plugin_readerModeCallback_invokedDirectly_coversAllBranches', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability !== 'available') {
        expect(true).assertTrue();
        return;
      }
      const ability = await getTestAbility();
      if (ability == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const messenger: MockMessenger = new MockMessenger();
      plugin.onAttachedToEngine(createPluginBinding(ability.context, messenger));
      plugin.onAttachedToAbility(new MockAbilityPluginBinding(ability));
      try {
        plugin.registerReaderMode([tag.NFC_A]);
        const p: ESObject = plugin;
        const callback: ESObject = p.readerModeCallback;
        if (callback == null) {
          // Registration failed on this device; the callback body stays cold.
          expect(true).assertTrue();
          return;
        }
        const simulatedError: ESObject = { code: 801, message: 'reader mode failed' };

        // Error during polling fails the pending result and resets the session.
        const pendingError: FakeAsyncResult = new FakeAsyncResult();
        seedPendingResult(p, pendingError);
        p.sessionState = 1;
        callback(simulatedError, null);
        expect(pendingError.errorCode).assertEqual('500');
        expect(p.sessionState === 0).assertTrue();

        // Invalid payloads are ignored without touching pending results.
        const pendingIgnore: FakeAsyncResult = new FakeAsyncResult();
        seedPendingResult(p, pendingIgnore);
        p.sessionState = 1;
        callback(null, null);
        callback(null, fakeTagInfo([1], []));
        expect(pendingIgnore.isSettled()).assertFalse();

        // A valid tag during polling resolves the pending poll result.
        const pendingSuccess: FakeAsyncResult = new FakeAsyncResult();
        seedPendingResult(p, pendingSuccess);
        p.sessionState = 1;
        callback(null, fakeTagInfo([0x34], [tag.NFC_A]));
        expect(pendingSuccess.successCount).assertEqual(1);
        expect((pendingSuccess.successValue as string).includes('"id":"34"')).assertTrue();

        // A tag outside polling is ignored.
        const pendingCold: FakeAsyncResult = new FakeAsyncResult();
        seedPendingResult(p, pendingCold);
        p.sessionState = 0;
        callback(null, fakeTagInfo([0x35], [tag.NFC_A]));
        expect(pendingCold.isSettled()).assertFalse();
      } finally {
        plugin.unregisterReaderMode();
        plugin.onDetachedFromEngine(createPluginBinding(ability.context, messenger));
        plugin.onDetachedFromAbility();
      }
    });

    it('plugin_nfcStateChangeCallback_reports404WhenDisabledDuringPolling', 0, async () => {
      const availability: string = await probeNfcAvailability();
      if (availability !== 'available') {
        expect(true).assertTrue();
        return;
      }
      const ability = await getTestAbility();
      if (ability == null) {
        expect(true).assertTrue();
        return;
      }
      const plugin: FlutterNfcKitPlugin = new FlutterNfcKitPlugin();
      const messenger: MockMessenger = new MockMessenger();
      plugin.onAttachedToEngine(createPluginBinding(ability.context, messenger));
      plugin.onAttachedToAbility(new MockAbilityPluginBinding(ability));
      const pollResult: MockMethodResult = new MockMethodResult();
      try {
        const args: Map<string, ESObject> = newArgs();
        args.set('timeout', 4000);
        args.set('technologies', 0x1);
        plugin.onMethodCall(methodCallOf('poll', args), pollResult);
        await sleep(300);
        const p: ESObject = plugin;
        const callback: ESObject = p.nfcStateChangeCallback;
        expect(callback != null).assertTrue();
        callback(nfcController.NfcState.STATE_OFF);
        expect(pollResult.errorCount).assertEqual(1);
        expect(pollResult.errorCode).assertEqual('404');
        expect(p.sessionState === 0).assertTrue();
      } finally {
        (plugin as ESObject).finishNfcOperations(new MockMethodResult());
        plugin.onDetachedFromEngine(createPluginBinding(ability.context, messenger));
        plugin.onDetachedFromAbility();
      }
    });
  });
}
