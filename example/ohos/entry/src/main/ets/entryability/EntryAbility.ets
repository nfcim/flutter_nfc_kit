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

import { FlutterAbility, FlutterEngine } from '@ohos/flutter_ohos';
import { GeneratedPluginRegistrant } from '../plugins/GeneratedPluginRegistrant';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import Want from '@ohos.app.ability.Want';
import { tag } from '@kit.ConnectivityKit';
import FlutterNfcKitPlugin from 'flutter_nfc_kit';
import { JSON } from '@kit.ArkTS';

export default class EntryAbility extends FlutterAbility {

  private plugin: FlutterNfcKitPlugin | null =null;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    super.onCreate(want, launchParam)
    let tagInfo : tag.TagInfo | null = null;
    try {
      tagInfo = tag.getTagInfo(want);
    } catch (error) {
      console.error("tag.getTagInfo catch error: " + error);
    }
    if (tagInfo == null || tagInfo == undefined) {
      console.error("no TagInfo to be created, ignore it.");
      return;
    }
    this.plugin?.handleTag(tagInfo)
  }

  onNewWant(want: Want, launchParams: AbilityConstant.LaunchParam): void {
    super.onNewWant(want, launchParams)
    let tagInfo : tag.TagInfo | null = null;
    try {
      tagInfo = tag.getTagInfo(want);
    } catch (error) {
      console.error("tag.getTagInfo catch error: " + error);
    }
    if (tagInfo == null || tagInfo == undefined) {
      console.error("no TagInfo to be created, ignore it.");
      return;
    }
    this.plugin?.handleTag(tagInfo)
  }

  configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    GeneratedPluginRegistrant.registerWith(flutterEngine)
    if (flutterEngine.getPlugins()?.get('FlutterNfcKitPlugin') instanceof FlutterNfcKitPlugin) {
      this.plugin = flutterEngine.getPlugins()?.get('FlutterNfcKitPlugin') as FlutterNfcKitPlugin;
    }
  }
}