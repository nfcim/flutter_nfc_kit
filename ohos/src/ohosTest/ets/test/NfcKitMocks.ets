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

import {
  FlutterPluginBinding, FlutterEngine, FlutterAssets, TextureRegistry,
  AbilityPluginBinding, NewWantListener, WindowFocusChangedListener, OnSaveStateListener,
  BinaryMessenger, BinaryReply, TaskQueue, TaskQueueOptions, MethodResult, MethodCall,
  EventSink,
} from '@ohos/flutter_ohos';
import { tag } from '@kit.ConnectivityKit';
import { common } from '@kit.AbilityKit';
import UIAbility from '@ohos.app.ability.UIAbility';
import AbilityDelegatorRegistry from '@ohos.app.ability.abilityDelegatorRegistry';

/** A BinaryMessenger stub that records handler registrations without a running engine. */
export class MockMessenger implements BinaryMessenger {
  public channels: string[] = [];
  public handlers: (Object | null)[] = [];

  makeBackgroundTaskQueue(options?: TaskQueueOptions): TaskQueue {
    return {} as TaskQueue;
  }

  send(channel: String, message: ArrayBuffer | null, callback?: BinaryReply | null): void {
  }

  setMessageHandler(channel: String, handler: Object | null, taskQueue?: TaskQueue, ...args: Object[]): void {
    this.channels.push(channel as string);
    this.handlers.push(handler);
  }

  hasChannel(channel: string): boolean {
    return this.channels.indexOf(channel) >= 0;
  }
}

/** An AbilityPluginBinding stub exposing only the ability reference the plugin uses. */
export class MockAbilityPluginBinding implements AbilityPluginBinding {
  private ability: UIAbility;

  constructor(ability: UIAbility) {
    this.ability = ability;
  }

  getAbility(): UIAbility {
    return this.ability;
  }

  addOnNewWantListener(listener: NewWantListener): void {
  }

  removeOnNewWantListener(listener: NewWantListener): void {
  }

  addOnWindowFocusChangedListener(listener: WindowFocusChangedListener): void {
  }

  removeOnWindowFocusChangedListener(listener: WindowFocusChangedListener): void {
  }

  addOnSaveStateListener(listener: OnSaveStateListener): void {
  }

  removeOnSaveStateListener(listener: OnSaveStateListener): void {
  }
}

/** A MethodResult stub that records every reply the plugin sends back to Flutter. */
export class MockMethodResult implements MethodResult {
  public successCount: number = 0;
  public successValue: ESObject = null;
  public errorCount: number = 0;
  public errorCode: string = '';
  public errorMessage: string = '';
  public notImplementedCount: number = 0;

  success(result: ESObject): void {
    this.successCount += 1;
    this.successValue = result;
  }

  error(errorCode: string, errorMessage: string, errorDetails: ESObject): void {
    this.errorCount += 1;
    this.errorCode = errorCode;
    this.errorMessage = errorMessage;
  }

  notImplemented(): void {
    this.notImplementedCount += 1;
  }

  isSettled(): boolean {
    return this.successCount + this.errorCount + this.notImplementedCount > 0;
  }
}

/** An EventSink stub that records events pushed through the NFC event channel. */
export class MockEventSink implements EventSink {
  public successValues: ESObject[] = [];
  public errorCodes: string[] = [];
  public shouldThrow: boolean = false;

  success(event: ESObject): void {
    if (this.shouldThrow) {
      throw new Error('sink broken');
    }
    this.successValues.push(event);
  }

  error(errorCode: string, errorMessage: string, errorDetails: ESObject): void {
    this.errorCodes.push(errorCode);
  }

  endOfStream(): void {
  }
}

/**
 * ArkTS rejects `null as T` because the compiler narrows the null literal back
 * to `null`. A null returned from a function keeps the declared return type.
 */
function nullable(): Object | null {
  return null;
}

export function nullContext(): common.Context {
  return nullable() as ESObject as common.Context;
}

function nullFlutterEngine(): FlutterEngine {
  return nullable() as ESObject as FlutterEngine;
}

function nullFlutterAssets(): FlutterAssets {
  return nullable() as ESObject as FlutterAssets;
}

function nullTextureRegistry(): TextureRegistry {
  return nullable() as ESObject as TextureRegistry;
}

export function createPluginBinding(context: common.Context, messenger: MockMessenger): FlutterPluginBinding {
  return new FlutterPluginBinding(
    context,
    nullFlutterEngine(),
    messenger,
    nullFlutterAssets(),
    nullTextureRegistry(),
  );
}

export async function getTestAbility(): Promise<UIAbility | null> {
  try {
    const ability: UIAbility = await AbilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
    if (ability != null && ability.context != null) {
      return ability;
    }
  } catch (err) {
  }
  return null;
}

export function methodCallOf(method: string, args: Map<string, ESObject>): MethodCall {
  return new MethodCall(method, args);
}

export function newArgs(): Map<string, ESObject> {
  return new Map<string, ESObject>();
}

/** Builds a TagInfo-shaped object without touching any real NFC stack. */
export function fakeTagInfo(uid: number[], tech: number[]): tag.TagInfo {
  const info: Record<string, Object> = {};
  info['uid'] = uid;
  info['technology'] = tech;
  return info as ESObject as tag.TagInfo;
}

export function sleep(ms: number): Promise<void> {
  return new Promise<void>((resolve: () => void) => {
    setTimeout(resolve, ms);
  });
}

export async function waitUntil(condition: () => boolean, timeoutMs: number = 3000): Promise<boolean> {
  const deadline: number = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    if (condition()) {
      return true;
    }
    await sleep(20);
  }
  return condition();
}

/** A stand-in for the plugin-internal AsyncMethodResult wrapper. */
export class FakeAsyncResult {
  public settled: boolean = false;
  public successCount: number = 0;
  public successValue: ESObject = null;
  public errorCount: number = 0;
  public errorCode: string = '';
  public errorMessage: string = '';
  public cancelCount: number = 0;

  setOnSettled(callback: () => void): void {
  }

  isSettled(): boolean {
    return this.settled;
  }

  success(value: ESObject): void {
    this.settled = true;
    this.successCount += 1;
    this.successValue = value;
  }

  error(errorCode: string, errorMessage: string, errorDetails: ESObject): void {
    this.settled = true;
    this.errorCount += 1;
    this.errorCode = errorCode;
    this.errorMessage = errorMessage;
  }

  notImplemented(): void {
    this.settled = true;
  }

  cancel(reason: string): void {
    if (this.settled) {
      return;
    }
    this.settled = true;
    this.cancelCount += 1;
    this.errorCode = '503';
    this.errorMessage = reason;
  }
}

/** Seeds the plugin's internal pendingResults set with a fake result. */
export function seedPendingResult(plugin: ESObject, result: FakeAsyncResult): void {
  const set: Set<ESObject> = new Set<ESObject>();
  set.add(result);
  plugin.pendingResults = set;
}
