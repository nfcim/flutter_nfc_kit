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

  private plugin: FlutterNfcKitPlugin | null = null;
  // 缓存后台NFC Intent的Want参数，解决plugin初始化时序问题
  // 当app被后台NFC标签Intent拉起时，onCreate先执行但plugin还未初始化（null）
  // configureFlutterEngine后才设置plugin，此时再处理缓存的Want
  private pendingWant: Want | null = null;
  private pendingTagInfo: tag.TagInfo | null = null;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    super.onCreate(want, launchParam)

    // 判断设备是否支持NFC Tag能力（参考鸿蒙官方文档）
    // 官方文档要求使用 canIUse("SystemCapability.Communication.NFC.Tag") 检查
    // 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag
    if (!canIUse("SystemCapability.Communication.NFC.Tag")) {
      console.error("NFC Tag System Capability not supported on this device");
      return;
    }

    // 处理NFC后台分发Intent：当app不在前台时，系统通过Intent拉起app
    // 此时plugin可能尚未初始化（configureFlutterEngine在onCreate之后执行），
    // 需要缓存Want和TagInfo，等plugin初始化后再处理
    this.processNfcIntent(want);
  }

  onDestroy(): void {
    // 清理缓存的NFC Intent数据（防御性编程：避免Flutter引擎初始化失败时缓存永远驻留）
    this.pendingWant = null;
    this.pendingTagInfo = null;
    console.log('EntryAbility: pending NFC data cleaned up in onDestroy');
    super.onDestroy();
  }

  onNewWant(want: Want, launchParams: AbilityConstant.LaunchParam): void {
    super.onNewWant(want, launchParams)
    // app已在前台时收到新的NFC Intent（singleInstance模式下onNewWant会被调用）
    // 此时plugin已初始化，可以直接处理
    this.processNfcIntent(want);
  }

  /**
   * 处理NFC Intent（前台分发 + 后台分发共用）
   *
   * NFC标签检测的两种模式：
   * 1. 前台分发（tag.on('readerMode'))：app在前台时，NFC标签通过readerMode回调直接接收
   *    - 无系统弹窗，app优先处理
   *    - 禁用卡模拟（纯读卡模式）
   *    - 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#tagonreadermode11
   *
   * 2. 后台分发（Intent）：app不在前台时，系统通过Intent（ohos.nfc.tag.action.TAG_FOUND）拉起app
   *    - module.json5 skills uris中声明tag-tech/*类型，系统匹配标签技术后发送Intent
   *    - onCreate(want)或onNewWant(want)接收Intent，通过tag.getTagInfo(want)获取标签信息
   *    - 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/nfc-tag-access-guide
   *
   * 两种模式互补：前台时readerMode优先接收；后台时Intent拉起app。
   */
  private processNfcIntent(want: Want): void {
    // 初始化ElementName（官方推荐从want参数初始化，用于tag.on('readerMode')注册）
    if (this.plugin != null) {
      this.plugin.initElementNameFromWant(want);
    } else {
      // plugin未初始化，缓存Want供后续处理
      this.pendingWant = want;
      console.log('Plugin not initialized yet, caching Want for later processing');
    }

    // 检查Want是否包含NFC标签数据（后台分发）
    // 前台分发模式下标签通过readerMode回调接收，不需要从Want提取
    // 但当app被后台NFC标签拉起时，Want中包含标签信息
    let tagInfo: tag.TagInfo | null = null;
    try {
      tagInfo = tag.getTagInfo(want);
    } catch (error) {
      console.error("tag.getTagInfo catch error: " + error);
    }

    if (tagInfo != null && tagInfo != undefined) {
      if (this.plugin != null) {
        // plugin已初始化，直接处理标签
        this.plugin.handleTag(tagInfo);
      } else {
        // plugin未初始化，缓存TagInfo供后续处理
        this.pendingTagInfo = tagInfo;
        console.log('Plugin not initialized yet, caching TagInfo for later processing');
      }
    }
  }


  configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    GeneratedPluginRegistrant.registerWith(flutterEngine)
    if (flutterEngine.getPlugins()?.get('FlutterNfcKitPlugin') instanceof FlutterNfcKitPlugin) {
      this.plugin = flutterEngine.getPlugins()?.get('FlutterNfcKitPlugin') as FlutterNfcKitPlugin;

      // 处理缓存的NFC Intent数据（解决后台分发时序问题）
      // 当app被后台NFC标签Intent拉起时，onCreate先执行但plugin=null，
      // configureFlutterEngine后才设置plugin，此时处理缓存的Want和TagInfo
      if (this.plugin != null) {
        if (this.pendingWant != null) {
          console.log('Processing cached Want after plugin initialization');
          this.plugin.initElementNameFromWant(this.pendingWant);
          this.pendingWant = null;
        }
        if (this.pendingTagInfo != null) {
          console.log('Processing cached TagInfo after plugin initialization');
          this.plugin.handleTag(this.pendingTagInfo);
          this.pendingTagInfo = null;
        }
      }
    }
  }
}
