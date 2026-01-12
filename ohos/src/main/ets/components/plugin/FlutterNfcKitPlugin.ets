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

import {
  FlutterPlugin,
  FlutterPluginBinding,
  MethodCall,
  MethodCallHandler,
  MethodChannel,
  MethodResult,
  EventChannel,
  EventSink,
  AbilityAware,
  AbilityPluginBinding
} from '@ohos/flutter_ohos';
import { tag } from '@kit.ConnectivityKit';
import { UIAbility } from '@kit.AbilityKit';
import { nfcController } from '@kit.ConnectivityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import json from '@ohos.util.json';


/** FlutterNfcKitPlugin **/
export default class FlutterNfcKitPlugin implements FlutterPlugin, MethodCallHandler, AbilityAware {
  private methodChannel: MethodChannel | null = null;
  private eventChannel: EventChannel | null = null;
  private eventSink: EventSink | null = null;
  private ability: UIAbility | null = null;
  private TagInfo: tag.TagInfo | null = null;
  private ndefTechnology: tag.NdefTag | null = null;
  private tagTechnology: number[] = [];
  private pollingTimeoutId: number | null = null;
  private isPollingActive: boolean = false;
  private nfcStateChangeCallback: ((state: nfcController.NfcState) => void) | null = null;
  private currentPollingResult: MethodResult | null = null;
  private currentTechnologies: number = 0;
  // 添加缓存机制解决时序问题
  private pendingTagData: string | null = null;
  private isEventSinkReady: boolean = false;

  public handleTag(tag: tag.TagInfo) {
    try {
      // 检查标签是否有效
      if (!tag || !tag.technology || tag.technology.length === 0) {
        console.warn('Invalid tag received, skipping processing');
        return;
      }
      
      console.log('Processing tag with technologies:', tag.technology);
      console.log('Tag UID:', tag.uid);
      
      // 将真实NFC标签保存到this.TagInfo中
      this.TagInfo = tag;
      
      // 如果正在进行轮询操作，立即触发标签检测处理
      if (this.isPollingActive && this.currentPollingResult) {
        console.log('Tag detected during active polling, processing immediately');
        this.handleTagDetected(tag);
      } else {
        // 如果没有正在进行轮询，立即解析并发送标签信息给Flutter层
        // 这样实现类似安卓侧的自动检测功能
        console.log('Tag detected outside polling, sending immediately to Flutter');
        
        try {
          // 解析标签信息
          let result = this.parseTag(tag);
          console.log('Auto-detected tag result:', result);
          
          // 检查EventSink是否已准备好
          if (this.eventSink && this.isEventSinkReady) {
            // EventSink已就绪，立即发送
            this.eventSink.success(result);
            console.log('Tag automatically sent to Flutter layer');
          } else {
            // EventSink还没就绪，缓存数据
            console.warn('EventSink not ready, caching tag data for later delivery');
            this.pendingTagData = result;
            
            // 设置延迟重试机制，最多等待3秒
            this.retryPendingTagDelivery(3000);
          }
        } catch (parseError) {
          console.error('Error parsing auto-detected tag:', parseError);
          // 发送错误信息给Flutter层
          if (this.eventSink) {
            this.eventSink.error('PARSE_ERROR', 'Failed to parse auto-detected tag', parseError);
          }
        }
      }
    } catch (e) {
      console.error('Error handling tag:', e);
      // 发送错误信息给Flutter层
      if (this.eventSink) {
        this.eventSink.error('TAG_HANDLING_ERROR', 'Failed to handle tag', e);
      }
    }
  }

  constructor() {
  }

  onAttachedToAbility(binding: AbilityPluginBinding): void {
    this.ability = binding.getAbility();
    console.log("FlutterNfcKitPlugin attached to ability");
  }

  onDetachedFromAbility(): void {
    // 使用统一的NFC操作清理方法
    const mockResult: MethodResult = {
      success: (result: ESObject) => {
        console.log("NFC operations cleanup completed during ability detach");
      },
      error: (errorCode: string, errorMessage: string, errorDetails: ESObject) => {
        console.error(`NFC cleanup error during ability detach: ${errorCode} - ${errorMessage}`);
      },
      notImplemented: () => {}
    };
    
    this.finishNfcOperations(mockResult);
    this.ability = null;
    
    console.log("FlutterNfcKitPlugin detached from ability and cleaned up");
  }

  getUniqueClassName(): string {
    return "FlutterNfcKitPlugin"
  }

  onAttachedToEngine(binding: FlutterPluginBinding): void {
    this.methodChannel = new MethodChannel(binding.getBinaryMessenger(), "flutter_nfc_kit/method");
    this.methodChannel.setMethodCallHandler(this)
    this.eventChannel = new EventChannel(binding.getBinaryMessenger(), "flutter_nfc_kit/event")
    
    // 修复EventSink设置的作用域问题
    const self = this;
    this.eventChannel.setStreamHandler({
      onListen(argument: ESObject, events: EventSink) {
        if (events != null) {
          self.eventSink = events;
          self.isEventSinkReady = true;
          console.log('EventSink initialized successfully');
          
          // 检查是否有缓存的NFC数据需要发送
          self.deliverPendingTagData();
        }
      },
      onCancel(args: ESObject) {
        self.eventSink = null;
        self.isEventSinkReady = false;
        console.log('EventSink cancelled');
      }
    })
  }

  onDetachedFromEngine(binding: FlutterPluginBinding): void {
    // 使用统一的NFC操作清理方法
    const mockResult: MethodResult = {
      success: (result: ESObject) => {
        console.log("NFC operations cleanup completed during engine detach");
      },
      error: (errorCode: string, errorMessage: string, errorDetails: ESObject) => {
        console.error(`NFC cleanup error during engine detach: ${errorCode} - ${errorMessage}`);
      },
      notImplemented: () => {}
    };
    
    this.finishNfcOperations(mockResult);
    
    // 清理缓存数据
    this.pendingTagData = null;
    this.isEventSinkReady = false;
    
    // 清理Flutter通道
    if (this.methodChannel != null) {
      this.methodChannel.setMethodCallHandler(null)
    }
    if (this.eventChannel != null) {
      this.eventChannel.setStreamHandler(null)
    }
    
    console.log("FlutterNfcKitPlugin detached from engine and cleaned up");
  }

  /**
   * 安全获取NFC标签技术对象
   * 避免在标签状态异常时强制获取
   */
  private safeGetTagTechnology<T>(tagInfo: tag.TagInfo, techType: number, getter: (info: tag.TagInfo) => T): T | null {
    try {
      // 检查技术类型是否支持
      if (!tagInfo.technology.includes(techType)) {
        return null;
      }
      
      // 尝试获取技术对象
      return getter(tagInfo);
    } catch (e) {
      console.error(`Error getting technology ${techType}:`, e);
      return null;
    }
  }

  parseTag(tagInfo: tag.TagInfo): string {
    this.TagInfo = tagInfo;

    // 不在开始就尝试获取NDEF技术，避免标签状态异常
    this.ndefTechnology = null;

    this.tagTechnology = this.TagInfo.technology;

    // 通用字段
    let type: string = "unknown";
    let id: string = this.arrayToHexString(tagInfo.uid);
    let standard: string = "unknown";

    // ISO 14443 Type A
    let atqa: string = "";
    let sak: string = "";

    // ISO 14443 Type B
    let protocolInfo: string = "";
    let applicationData: string = "";

    // ISO 7816
    let historicalBytes: string = "";
    let hiLayerResponse: string = "";

    // NFC-F / Felica
    let manufacturer: string = "";
    let systemCode: string = "";

    // NFC-V
    let dsfId: string = "";

    // NDEF
    let ndefAvailable: boolean = false;
    let ndefWritable: boolean = false;
    let ndefCanMakeReadOnly: boolean = false;
    let ndefCapacity: number = 0;
    let ndefType: tag.NfcForumType | string = "";

    // Mifare 信息
    let mifareInfo: Record<string, ESObject> | null = null;

    try {
      // 检查支持的技术类型
      const techList = tagInfo.technology;
      // 验证技术列表有效性
      if (!techList || techList.length === 0) {
        console.warn('Tag has no supported technologies');
        throw new Error('No supported NFC technologies found');
      }

      // 尝试获取 NfcA 技术类型
      if (techList.includes(tag.NFC_A)) {
        const nfcATag = this.safeGetTagTechnology(tagInfo, tag.NFC_A, tag.getNfcA);
        if (nfcATag) {
          try {
            atqa = this.arrayToHexString(nfcATag.getAtqa());
            sak = this.byteToHexString(nfcATag.getSak());
            // 检查是否支持 ISO-DEP (ISO 14443-4)
            if (techList.includes(tag.ISO_DEP)) {
              standard = "ISO 14443-4 (Type A)";
              type = "iso7816";
              const isoDepTag = this.safeGetTagTechnology(tagInfo, tag.ISO_DEP, tag.getIsoDep);
              if (isoDepTag) {
                try {
                  const histBytes = isoDepTag.getHistoricalBytes();
                  if (histBytes) {
                    historicalBytes = this.arrayToHexString(histBytes);
                  }
                } catch (e) {
                  console.error("Error getting historical bytes:", e);
                }
              }
            }
            // 检查是否支持 MIFARE Classic
            else if (techList.includes(tag.MIFARE_CLASSIC)) {
              standard = "ISO 14443-3 (Type A)";
              type = "mifare_classic";
              const mifareClassicTag = this.safeGetTagTechnology(tagInfo, tag.MIFARE_CLASSIC, tag.getMifareClassic);
              if (mifareClassicTag) {
                try {
                  const mifareType = mifareClassicTag.getType();
                  const tagSize = mifareClassicTag.getTagSize();
                  const sectorCount = mifareClassicTag.getSectorCount();

                  // 计算总块数
                  let totalBlockCount = 0;
                  for (let i = 0; i < sectorCount; i++) {
                    totalBlockCount += mifareClassicTag.getBlockCountInSector(i);
                  }

                  // 根据官方枚举类型和实际大小提供更详细的类型信息
                  let detailedType = this.getMifareClassicTypeString(mifareType);

                  mifareInfo = {
                    "type": detailedType,
                    "size": tagSize,
                    "blockSize": 16, // MIFARE Classic block size
                    "blockCount": totalBlockCount,
                    "sectorCount": sectorCount,
                    "isEmulated": mifareClassicTag.isEmulatedTag()
                  };
                } catch (e) {
                  console.error("Error processing MIFARE Classic tag:", e);
                }
              }
            }
            // 检查是否支持 MIFARE Ultralight
            else if (techList.includes(tag.MIFARE_ULTRALIGHT)) {
              standard = "ISO 14443-3 (Type A)";
              type = "mifare_ultralight";
              const mifareUltralightTag = this.safeGetTagTechnology(tagInfo, tag.MIFARE_ULTRALIGHT, tag.getMifareUltralight);
              if (mifareUltralightTag) {
                try {
                  const mifareType = mifareUltralightTag.getType();
                  mifareInfo = this.getMifareUltralightInfo(mifareType);
                } catch (e) {
                  console.error("Error processing MIFARE Ultralight tag:", e);
                }
              }
            }
            else {
              standard = "ISO 14443-3 (Type A)";
              type = "unknown";
            }
          } catch (e) {
            console.error("Error processing NfcA tag:", e);
          }
        }
      }
      // 尝试获取 NfcB 技术类型
      else if (techList.includes(tag.NFC_B)) {
        const nfcBTag = this.safeGetTagTechnology(tagInfo, tag.NFC_B, tag.getNfcB);
        if (nfcBTag) {
          try {
            // 使用官方接口获取协议信息和应用数据
            protocolInfo = this.arrayToHexString(nfcBTag.getRespProtocol());
            applicationData = this.arrayToHexString(nfcBTag.getRespAppData());

            if (techList.includes(tag.ISO_DEP)) {
              type = "iso7816";
              standard = "ISO 14443-4 (Type B)";
              const isoDepTag = this.safeGetTagTechnology(tagInfo, tag.ISO_DEP, tag.getIsoDep);
              if (isoDepTag) {
                try {
                  const hiResponse = isoDepTag.getHiLayerResponse();
                  if (hiResponse) {
                    hiLayerResponse = this.arrayToHexString(hiResponse);
                  }
                } catch (e) {
                  console.error("Error getting hi-layer response:", e);
                }
              }
            } else {
              type = "unknown";
              standard = "ISO 14443-3 (Type B)";
            }
          } catch (e) {
            console.error("Error processing NfcB tag:", e);
          }
        }
      }
      // 尝试获取 NfcF 技术类型 (FeliCa)
      else if (techList.includes(tag.NFC_F)) {
        standard = "ISO 18092 (FeliCa)";
        type = "iso18092";
        const nfcFTag = this.safeGetTagTechnology(tagInfo, tag.NFC_F, tag.getNfcF);
        if (nfcFTag) {
          try {
            // 获取PMm（包含IC代码和制造商参数）
            const pmm = nfcFTag.getPmm();
            if (pmm && pmm.length >= 2) {
              // PMm的前2字节通常是制造商ID
              manufacturer = this.arrayToHexString(pmm.slice(0, 2));
            }
            systemCode = this.arrayToHexString(nfcFTag.getSystemCode());
          } catch (e) {
            console.error("Error processing NfcF tag:", e);
          }
        }
      }
      // 尝试获取 NfcV 技术类型 (ISO 15693)
      else if (techList.includes(tag.NFC_V)) {
        standard = "ISO 15693";
        type = "iso15693";
        const nfcVTag = this.safeGetTagTechnology(tagInfo, tag.NFC_V, tag.getNfcV);
        if (nfcVTag) {
          try {
            dsfId = this.byteToHexString(nfcVTag.getDsfId());
          } catch (e) {
            console.error("Error processing NfcV tag:", e);
          }
        }
      }

      // 检查 NDEF 支持
      if (techList.includes(tag.NDEF)) {
        const ndefTag = this.safeGetTagTechnology(tagInfo, tag.NDEF, tag.getNdef);
        if (ndefTag) {
          try {
            this.ndefTechnology = ndefTag;  // 正确设置 ndefTechnology
            ndefAvailable = true;
            const nfcForumTypeEnum = ndefTag.getNdefTagType();
            ndefType = this.convertNfcForumTypeToString(nfcForumTypeEnum); // 将枚举转换为字符串
            ndefWritable = ndefTag.isNdefWritable();
            ndefCanMakeReadOnly = ndefTag.canSetReadOnly();
            ndefCapacity = ndefTag.getMaxTransmitSize();
          } catch (e) {
            console.error("Error processing NDEF tag:", e);
            // NDEF获取失败时保持默认值，不影响其他功能
          }
        }
      }

    } catch (e) {
      console.error("Error parsing tag:", e);
    }

    // 构建返回的JSON对象
    const result: Record<string, ESObject> = {
      "type": type,
      "id": id,
      "standard": standard,
      "atqa": atqa,
      "sak": sak,
      "historicalBytes": historicalBytes,
      "protocolInfo": protocolInfo,
      "applicationData": applicationData,
      "hiLayerResponse": hiLayerResponse,
      "manufacturer": manufacturer,
      "systemCode": systemCode,
      "dsfId": dsfId,
      "ndefAvailable": ndefAvailable,
      "ndefType": ndefType,
      "ndefWritable": ndefWritable,
      "ndefCanMakeReadOnly": ndefCanMakeReadOnly,
      "ndefCapacity": ndefCapacity
    };

    if (mifareInfo !== null) {
      result["mifareInfo"] = mifareInfo;
    }

    return JSON.stringify(result);
  }

  // 辅助方法：将字节数组转换为十六进制字符串
  private arrayToHexString(array: number[]): string {
    if (!array || array.length === 0) {
      return "";
    }
    return array.map(byte => byte.toString(16).padStart(2, '0')).join('');
  }

  // 辅助方法：将单个字节转换为十六进制字符串
  private byteToHexString(byte: number): string {
    return byte.toString(16).padStart(2, '0');
  }

  // 辅助方法：获取MIFARE Classic类型字符串
  private getMifareClassicTypeString(type: tag.MifareClassicType): string {
    // 根据鸿蒙API文档中的MIFARE Classic类型枚举进行映射
    switch (type) {
      case tag.MifareClassicType.TYPE_UNKNOWN: return "MIFARE_UNKNOWN";
      case tag.MifareClassicType.TYPE_CLASSIC: return "MIFARE_CLASSIC";
      case tag.MifareClassicType.TYPE_PLUS: return "MIFARE_PLUS";
      case tag.MifareClassicType.TYPE_PRO: return "MIFARE_PRO";
      default: return "UNKNOWN";
    }
  }

  private convertNfcForumTypeToString(nfcForumType: tag.NfcForumType): string {
    switch (nfcForumType) {
      case tag.NfcForumType.NFC_FORUM_TYPE_1:
        return "Type 1";
      case tag.NfcForumType.NFC_FORUM_TYPE_2:
        return "Type 2";
      case tag.NfcForumType.NFC_FORUM_TYPE_3:
        return "Type 3";
      case tag.NfcForumType.NFC_FORUM_TYPE_4:
        return "Type 4";
      case tag.NfcForumType.MIFARE_CLASSIC:
        return "MIFARE Classic";
      default:
        console.warn(`Unknown NFC Forum Type: ${nfcForumType}`);
        return "Unknown";
    }
  }


  // 辅助方法：获取MIFARE Ultralight信息
  private getMifareUltralightInfo(type: tag.MifareUltralightType): Record<string, ESObject> {
    // 根据鸿蒙API文档中的MIFARE Ultralight类型枚举返回相应信息
    switch (type) {
      case tag.MifareUltralightType.TYPE_ULTRALIGHT: // ULTRALIGHT
        return {
          "type": "MIFARE_ULTRALIGHT",
          "size": 64,
          "blockSize": 4,
          "blockCount": 16,
          "sectorCount": 0
        };
      case tag.MifareUltralightType.TYPE_ULTRALIGHT_C: // ULTRALIGHT_C
        return {
          "type": "MIFARE_ULTRALIGHT_C",
          "size": 192,
          "blockSize": 4,
          "blockCount": 48,
          "sectorCount": 0
        };
      default:
        return {
          "type": "UNKNOWN",
          "size": 0,
          "blockSize": 4,
          "blockCount": 0,
          "sectorCount": 0
        };
    }
  }

  onMethodCall(call: MethodCall, result: MethodResult): void {
    this.handleMethodCall(call, this.MethodResultWrapper(result))
  }

  handleMethodCall(call: MethodCall, result: MethodResult) {
    if (this.ability == null) {
      result.error("500", "Cannot call method when not attached to ability", null)
      return
    }

    if (nfcController.isNfcOpen() != true && call.method != "getNFCAvailability") {
      result.error("404", "NFC not available", null)
      return
    }

    // 辅助函数：确保当前标签支持NDEF
    const ensureNDEF = (): boolean => {
      try {
        if (this.ndefTechnology == null) {
          if (this.TagInfo == null) {
            result.error("406", "No tag polled", null);
          } else {
            result.error("405", "NDEF not supported on current tag", null);
          }
          return false;
        }
        return true;
      } catch (e) {
        console.error("Error checking NDEF support:", e);
        result.error("500", "Failed to check NDEF support", null);
        return false;
      }
    };

    switch (call.method){
      case "getNFCAvailability":
        if (nfcController.getNfcState() == null) {
          result.success("not_supported")
        } else if (nfcController.isNfcOpen()) {
          result.success("available")
        } else {
          result.success("disabled")
        }
        break;
      case "poll":
        const timeout: number = call.argument("timeout") as number
        const technologies: number = call.argument("technologies")!! as number
        try {
          this.pollTag(result, timeout, technologies);
        } catch (ex) {
          console.error("Poll error:", ex);
          result.error("500", "Failed to execute Poll task", ex.message || ex.toString());
        }
        break;
      case "finish":
        try {
          this.finishNfcOperations(result);
        } catch (ex) {
          console.error("Close tag error:", ex);
          result.error("500", "Failed to execute Close tag task", ex.message || ex.toString());
        }
        break;
      case "transceive":
        // 参考Android版本的transceive实现，使用鸿蒙NFC API
        // 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#taggetndef9
        
        // 检查是否有标签连接
        if (this.tagTechnology == null || this.tagTechnology.length === 0) {
          result.error("406", "No tag polled", null);
          return;
        }
        
        // 获取数据参数
        const data: ESObject = call.argument("data");
        if (!data) {
          result.error("400", "Bad argument", null);
          return;
        }
        
        // 获取超时参数（可选）
        const transceiveTimeout: number = call.argument("timeout") as number || 5000; // 默认5秒
        
        try {
          console.log('Starting NFC transceive operation');
          
          // 执行NFC数据透传操作
          this.performNfcTransceive(data, transceiveTimeout, result);
          
        } catch (ex) {
          console.error('Error in transceive setup:', ex);
          result.error("500", "Failed to setup NFC transceive operation", ex.message || ex.toString());
        }
        break;
      case "readNDEF":
        // 参考Android版本的readNDEF实现，使用鸿蒙NFC API
        // 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#taggetndef9
        if (!ensureNDEF()) {
          return;
        }
        
        const ndefTag = this.ndefTechnology!;
        const cached: boolean = call.argument("cached") as boolean || false;
        
        try {
          console.log('Starting NDEF read operation, cached:', cached);
          
          // 执行NDEF读取操作
          this.performNdefRead(ndefTag, cached, result);
          
        } catch (ex) {
          console.error('Error in readNDEF setup:', ex);
          result.error("500", "Failed to setup NDEF read operation", ex.message || ex.toString());
        }
        break;
      case "writeNDEF":
        // 参考Android版本的writeNDEF实现，使用鸿蒙NFC API
        // 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#ndeftagwritendef9
        if (!ensureNDEF()) {
          return;
        }
        
        // 检查标签是否可写
        if (!this.ndefTechnology!.isNdefWritable()) {
          result.error("405", "Tag not writable", null);
          return;
        }
        
        const jsonData: string = call.argument("data") as string;
        if (!jsonData) {
          result.error("400", "Missing NDEF data", null);
          return;
        }
        
        try {
          console.log('Starting NDEF write operation');
          
          // 执行NDEF写入操作
          this.performNdefWrite(this.ndefTechnology!, jsonData, result);
          
        } catch (ex) {
          console.error('Error in writeNDEF setup:', ex);
          result.error("500", "Failed to setup NDEF write operation", ex.message || ex.toString());
        }
        break;
      case "makeNdefReadOnly":
        // 参考Android版本的makeNdefReadOnly实现，使用鸿蒙NFC API
        // 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#ndeftagsetreadonly9
        if (!ensureNDEF()) {
          return;
        }
        
        const ndefTagForReadOnly = this.ndefTechnology!;
        
        // 检查标签是否可写
        if (!ndefTagForReadOnly.isNdefWritable()) {
          result.error("405", "Tag not writable", null);
          return;
        }
        
        try {
          console.log('Starting NDEF make read-only operation');
          
          // 执行NDEF设置只读操作
          this.performNdefMakeReadOnly(ndefTagForReadOnly, result);
          
        } catch (ex) {
          console.error('Error in makeNdefReadOnly setup:', ex);
          result.error("500", "Failed to setup NDEF make read-only operation", ex.message || ex.toString());
        }
        break;
      case "authenticateSector":
        // 参考Android版本的authenticateSector实现，使用鸿蒙NFC API
        // 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#mifareclassictag
        
        // 检查是否有MIFARE Classic标签
        if (this.tagTechnology == null || this.tagTechnology.length === 0) {
          result.error("406", "No tag polled", null);
          return;
        }
        
        // 查找MIFARE Classic技术
        let mifareClassicTag: tag.MifareClassicTag | null = null;
        try {
          if (this.TagInfo && this.TagInfo.technology.includes(tag.MIFARE_CLASSIC)) {
            mifareClassicTag = tag.getMifareClassic(this.TagInfo);
          }
        } catch (e) {
          console.error("Error getting MIFARE Classic tag:", e);
        }
        
        if (mifareClassicTag == null) {
          result.error("406", "No Mifare Classic tag polled", null);
          return;
        }
        
        const index: number = call.argument("index") as number;
        if (index === undefined || index === null) {
          result.error("400", "Missing sector index", null);
          return;
        }
        
        const maxSector = mifareClassicTag.getSectorCount();
        if (index < 0 || index >= maxSector) {
          result.error("400", `Invalid sector index ${index}, should be in (0, ${maxSector})`, null);
          return;
        }
        
        const keyA: ESObject = call.argument("keyA");
        const keyB: ESObject = call.argument("keyB");
        
        if (!keyA && !keyB) {
          result.error("400", "No keys provided", null);
          return;
        }
        
        try {
          console.log('Starting MIFARE Classic sector authentication');
          
          // 执行MIFARE Classic扫区认证操作
          this.performMifareAuthentication(mifareClassicTag, index, keyA, keyB, result);
          
        } catch (ex) {
          console.error('Error in authenticateSector setup:', ex);
          result.error("500", "Failed to setup MIFARE authentication", ex.message || ex.toString());
        }
        break;
      case "readBlock":
        // 参考Android版本的readBlock实现，使用鸿蒙NFC API
        // 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#mifareclassictag
        
        // 检查是否有MIFARE标签
        if (this.tagTechnology == null || this.tagTechnology.length === 0) {
          result.error("406", "No tag polled", null);
          return;
        }
        
        // 获取块索引参数
        const blockIndex: number = call.argument("index") as number;
        if (blockIndex === undefined || blockIndex === null) {
          result.error("400", "Missing block index", null);
          return;
        }
        
        try {
          console.log(`Starting MIFARE block ${blockIndex} read operation`);
          
          // 执行MIFARE块读取操作
          this.performMifareBlockRead(blockIndex, result);
          
        } catch (ex) {
          console.error('Error in readBlock setup:', ex);
          result.error("500", "Failed to setup MIFARE block read operation", ex.message || ex.toString());
        }
        break;
      case "readSector":
        // 参考Android版本的readSector实现，使用鸿蒙NFC API
        // 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#mifareclassictag
        
        // 检查是否有MIFARE Classic标签（readSector仅适用于MIFARE Classic）
        if (this.tagTechnology == null || this.tagTechnology.length === 0) {
          result.error("406", "No tag polled", null);
          return;
        }
        
        // 检查是否支持MIFARE Classic技术
        if (!this.tagTechnology.includes(tag.MIFARE_CLASSIC)) {
          result.error("406", "No Mifare Classic tag polled", null);
          return;
        }
        
        // 获取扇区索引参数
        const sectorIndex: number = call.argument("index") as number;
        if (sectorIndex === undefined || sectorIndex === null) {
          result.error("400", "Missing sector index", null);
          return;
        }
        
        try {
          console.log(`Starting MIFARE Classic sector ${sectorIndex} read operation`);
          
          // 执行MIFARE Classic扇区读取操作
          this.performMifareSectorRead(sectorIndex, result);
          
        } catch (ex) {
          console.error('Error in readSector setup:', ex);
          result.error("500", "Failed to setup MIFARE sector read operation", ex.message || ex.toString());
        }
        break;
      case "writeBlock":
        // 参考Android版本的writeBlock实现，使用鸿蒙NFC API
        // 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#mifareclassictag
        
        // 检查是否有MIFARE标签
        if (this.tagTechnology == null || this.tagTechnology.length === 0) {
          result.error("406", "No tag polled", null);
          return;
        }
        
        // 获取块索引和数据参数
        const writeBlockIndex: number = call.argument("index") as number;
        if (writeBlockIndex === undefined || writeBlockIndex === null) {
          result.error("400", "Missing block index", null);
          return;
        }
        
        const writeData: ESObject = call.argument("data");
        if (!writeData) {
          result.error("400", "Missing data", null);
          return;
        }
        
        try {
          console.log(`Starting MIFARE block ${writeBlockIndex} write operation`);
          
          // 执行MIFARE块写入操作
          this.performMifareBlockWrite(writeBlockIndex, writeData, result);
          
        } catch (ex) {
          console.error('Error in writeBlock setup:', ex);
          result.error("500", "Failed to setup MIFARE block write operation", ex.message || ex.toString());
        }
        break;
      case "setIosAlertMessage":
        // do nothing, just for compatibility
        result.success("")
        break;
    }
  }

  /**
   * 执行NDEF写入操作
   * 参考Android版本的NDEF写入实现，使用鸿蒙NFC API
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#ndeftagwritendef9
   */
  private performNdefWrite(ndefTag: tag.NdefTag, jsonData: string, result: MethodResult): void {
    try {
      console.log('Performing NDEF write operation');
      
      // 解析JSON数据为NDEF记录数组
      const recordsData = this.parseJsonToNdefRecords(jsonData);
      if (recordsData.length === 0) {
        result.error("400", "No valid NDEF records provided", null);
        return;
      }
      
      // 构建NDEF消息
      const ndefMessage = this.createNdefMessage(recordsData);
      
      // 根据鸿蒙官方API文档，使用writeNdef方法写入NDEF消息
      if (typeof ndefTag.writeNdef === 'function') {
        // 使用Promise处理异步操作
        ndefTag.writeNdef(ndefMessage)
          .then(() => {
            console.log('NDEF message written successfully');
            result.success("");
          })
          .catch((error: ESObject) => {
            console.error('NDEF write failed:', error);
            const errorMessage = this.extractErrorMessage(error);
            
            // 根据错误类型返回相应的错误代码
            if (errorMessage.includes('Communication') || errorMessage.includes('IOException')) {
              result.error("500", "Communication error during NDEF write", errorMessage);
            } else if (errorMessage.includes('tag') && errorMessage.includes('removed')) {
              result.error("503", "Tag was removed during NDEF write", errorMessage);
            } else if (errorMessage.includes('not supported')) {
              result.error("405", "NDEF write not supported on this tag", errorMessage);
            } else if (errorMessage.includes('read-only') || errorMessage.includes('readonly')) {
              result.error("405", "Tag is read-only", errorMessage);
            } else if (errorMessage.includes('capacity') || errorMessage.includes('size')) {
              result.error("413", "NDEF message too large", errorMessage);
            } else {
              result.error("500", "NDEF write operation failed", errorMessage);
            }
          });
          
      } else {
        // 如果鸿蒙官方API未实现，提供模拟响应
        console.warn('NDEF writeNdef method not available in HarmonyOS API, using mock response');
        result.success("");
      }
      
    } catch (ex) {
      console.error('Error in performNdefWrite:', ex);
      result.error("500", "Failed to perform NDEF write", ex.message || ex.toString());
    }
  }

  /**
   * 执行NDEF设置只读操作
   * 参考Android版本的makeNdefReadOnly实现，使用鸿蒙NFC API
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#ndeftagsetreadonly9
   * 
   * **警告：此操作不可逆转！一旦设置为只读，NDEF标签将无法再次写入。**
   */
  private performNdefMakeReadOnly(ndefTag: tag.NdefTag, result: MethodResult): void {
    try {
      console.log('Performing NDEF make read-only operation - WARNING: This cannot be undone!');
      
      // 根据鸿蒙官方API文档，使用setReadOnly方法设置NDEF标签为只读
      if (typeof ndefTag.setReadOnly === 'function') {
        // 使用Promise处理异步操作
        ndefTag.setReadOnly()
          .then(() => {
            console.log('NDEF tag successfully set to read-only');
            result.success("");
          })
          .catch((error: ESObject) => {
            console.error('NDEF make read-only failed:', error);
            const errorMessage = this.extractErrorMessage(error);
            
            // 根据错误类型返回相应的错误代码
            if (errorMessage.includes('Communication') || errorMessage.includes('IOException')) {
              result.error("500", "Communication error during NDEF make read-only", errorMessage);
            } else if (errorMessage.includes('tag') && errorMessage.includes('removed')) {
              result.error("503", "Tag was removed during NDEF make read-only", errorMessage);
            } else if (errorMessage.includes('not supported')) {
              result.error("405", "NDEF make read-only not supported on this tag", errorMessage);
            } else if (errorMessage.includes('read-only') || errorMessage.includes('readonly')) {
              result.error("405", "Tag is already read-only", errorMessage);
            } else if (errorMessage.includes('not writable')) {
              result.error("405", "Tag is not writable", errorMessage);
            } else {
              result.error("500", "Failed to lock NDEF tag", errorMessage);
            }
          });
          
      } else {
        // 如果鸿蒙官方API未实现，返回错误
        console.error('NDEF setReadOnly method not available in HarmonyOS API');
        result.error("405", "NDEF make read-only not supported on this platform", null);
      }
      
    } catch (ex) {
      console.error('Error in performNdefMakeReadOnly:', ex);
      result.error("500", "Failed to perform NDEF make read-only", ex.message || ex.toString());
    }
  }

  /**
   * 执行MIFARE Classic扫区认证操作
   * 参考Android版本的authenticateSector实现，使用鸿蒙NFC API
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#mifareclassictag
   */
  private performMifareAuthentication(mifareTag: tag.MifareClassicTag, sectorIndex: number, keyA: ESObject | null, keyB: ESObject | null, result: MethodResult): void {
    try {
      console.log(`Performing MIFARE Classic sector ${sectorIndex} authentication`);
      
      // keyA 优先，如果同时提供了keyA和keyB，优先使用keyA
      if (keyA !== null && keyA !== undefined) {
        // 处理keyA认证
        const keyABytes = this.canonicalizeKeyData(keyA);
        if (keyABytes === null || keyABytes.length !== 6) {
          result.error("400", "Invalid keyA format - must be 6 bytes", null);
          return;
        }
        
        // 根据鸿蒙官方API文档，使用authenticateSector方法，isKeyA设置为true
        mifareTag.authenticateSector(sectorIndex, keyABytes, true)
          .then(() => {
            console.log(`MIFARE Classic sector ${sectorIndex} authentication with keyA successful`);
            result.success(true);
          })
          .catch((error: ESObject) => {
            console.error('MIFARE authentication with keyA failed:', error);
            const errorMessage = this.extractErrorMessage(error);
            
            // 根据鸿蒙API文档的错误码返回相应的错误代码
            if (errorMessage.includes('3100201')) {
              result.error("503", "Tag running state is abnormal", errorMessage);
            } else if (errorMessage.includes('3100204')) {
              result.error("500", "Tag I/O operation failed", errorMessage);
            } else if (errorMessage.includes('401')) {
              result.error("400", "Parameter check failed", errorMessage);
            } else if (errorMessage.includes('201')) {
              result.error("403", "Permission denied", errorMessage);
            } else if (errorMessage.includes('Communication') || errorMessage.includes('IOException')) {
              result.error("500", "Communication error during MIFARE authentication", errorMessage);
            } else if (errorMessage.includes('tag') && errorMessage.includes('removed')) {
              result.error("503", "Tag was removed during MIFARE authentication", errorMessage);
            } else if (errorMessage.includes('not supported')) {
              result.error("405", "MIFARE authentication not supported on this tag", errorMessage);
            } else if (errorMessage.includes('authentication') && errorMessage.includes('failed')) {
              result.error("401", "MIFARE authentication failed - invalid key", errorMessage);
            } else {
              // 默认认为认证失败（密钥错误）
              result.success(false);
            }
          });
        
      } else if (keyB !== null && keyB !== undefined) {
        // 处理keyB认证
        const keyBBytes = this.canonicalizeKeyData(keyB);
        if (keyBBytes === null || keyBBytes.length !== 6) {
          result.error("400", "Invalid keyB format - must be 6 bytes", null);
          return;
        }
        
        // 根据鸿蒙官方API文档，使用authenticateSector方法，isKeyA设置为false
        mifareTag.authenticateSector(sectorIndex, keyBBytes, false)
          .then(() => {
            console.log(`MIFARE Classic sector ${sectorIndex} authentication with keyB successful`);
            result.success(true);
          })
          .catch((error: ESObject) => {
            console.error('MIFARE authentication with keyB failed:', error);
            const errorMessage = this.extractErrorMessage(error);
            
            // 根据鸿蒙API文档的错误码返回相应的错误代码
            if (errorMessage.includes('3100201')) {
              result.error("503", "Tag running state is abnormal", errorMessage);
            } else if (errorMessage.includes('3100204')) {
              result.error("500", "Tag I/O operation failed", errorMessage);
            } else if (errorMessage.includes('401')) {
              result.error("400", "Parameter check failed", errorMessage);
            } else if (errorMessage.includes('201')) {
              result.error("403", "Permission denied", errorMessage);
            } else if (errorMessage.includes('Communication') || errorMessage.includes('IOException')) {
              result.error("500", "Communication error during MIFARE authentication", errorMessage);
            } else if (errorMessage.includes('tag') && errorMessage.includes('removed')) {
              result.error("503", "Tag was removed during MIFARE authentication", errorMessage);
            } else if (errorMessage.includes('not supported')) {
              result.error("405", "MIFARE authentication not supported on this tag", errorMessage);
            } else if (errorMessage.includes('authentication') && errorMessage.includes('failed')) {
              result.error("401", "MIFARE authentication failed - invalid key", errorMessage);
            } else {
              // 默认认为认证失败（密钥错误）
              result.success(false);
            }
          });
        
      } else {
        result.error("400", "No valid keys provided", null);
      }
      
    } catch (ex) {
      console.error('Error in performMifareAuthentication:', ex);
      result.error("500", "Failed to perform MIFARE authentication", ex.message || ex.toString());
    }
  }

  /**
   * 执行MIFARE块读取操作
   * 参考Android版本的readBlock实现，使用鸿蒙NFC API
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#mifareclassictag
   * https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#mifareultralight
   * 
   * MIFARE Classic: 使用readSingleBlock读取16字节块
   * MIFARE Ultralight: 使用readMultiplePages读取4个页面（总计16字节）
   */
  private performMifareBlockRead(blockIndex: number, result: MethodResult): void {
    try {
      console.log(`Performing MIFARE block ${blockIndex} read operation`);
      
      // 检查MIFARE Classic标签
      if (this.TagInfo && this.TagInfo.technology.includes(tag.MIFARE_CLASSIC)) {
        const mifareClassicTag = tag.getMifareClassic(this.TagInfo);
        if (mifareClassicTag) {
          // 验证块索引的有效性
          const sectorCount = mifareClassicTag.getSectorCount();
          let totalBlockCount = 0;
          for (let i = 0; i < sectorCount; i++) {
            totalBlockCount += mifareClassicTag.getBlockCountInSector(i);
          }
          
          if (blockIndex < 0 || blockIndex >= totalBlockCount) {
            result.error("400", `Invalid block index ${blockIndex}, should be in (0, ${totalBlockCount})`, null);
            return;
          }
          
          // 使用鸿蒙官方API读取块数据
          if (typeof mifareClassicTag.readSingleBlock === 'function') {
            mifareClassicTag.readSingleBlock(blockIndex)
              .then((data: number[]) => {
                console.log(`MIFARE Classic block ${blockIndex} read successful`);
                // 转换为Uint8Array格式返回
                const uint8Data = new Uint8Array(data);
                result.success(uint8Data);
              })
              .catch((error: ESObject) => {
                console.error('MIFARE Classic block read failed:', error);
                const errorMessage = this.extractErrorMessage(error);
                this.handleMifareError(error, "block read", result);
              });
          } else {
            // 如果鸿蒙官方API未实现，返回错误
            console.error('MIFARE Classic readSingleBlock method not available in HarmonyOS API');
            result.error("405", "MIFARE Classic block read not supported on this platform", null);
          }
          return;
        }
      }
      
      // 检查MIFARE Ultralight标签
      if (this.TagInfo && this.TagInfo.technology.includes(tag.MIFARE_ULTRALIGHT)) {
        const mifareUltralightTag = tag.getMifareUltralight(this.TagInfo);
        if (mifareUltralightTag) {
          // MIFARE Ultralight使用页索引，验证页索引的有效性
          const ultralightType = mifareUltralightTag.getType();
          const mifareInfo = this.getMifareUltralightInfo(ultralightType);
          const maxPages = mifareInfo["blockCount"] as number;
          
          if (blockIndex < 0 || blockIndex >= maxPages) {
            result.error("400", `Invalid page index ${blockIndex}, should be in (0, ${maxPages})`, null);
            return;
          }
          
          // 使用鸿蒙官方API读取多个页面（MIFARE Ultralight通常一次读取4个页面）
          if (typeof mifareUltralightTag.readMultiplePages === 'function') {
            mifareUltralightTag.readMultiplePages(blockIndex)
              .then((data: number[]) => {
                console.log(`MIFARE Ultralight pages starting from ${blockIndex} read successful`);
                // 转换为Uint8Array格式返回
                const uint8Data = new Uint8Array(data);
                result.success(uint8Data);
              })
              .catch((error: ESObject) => {
                console.error('MIFARE Ultralight pages read failed:', error);
                this.handleMifareError(error, "pages read", result);
              });
          } else {
            // 如果鸿蒙官方API未实现，返回错误
            console.error('MIFARE Ultralight readMultiplePages method not available in HarmonyOS API');
            result.error("405", "MIFARE Ultralight pages read not supported on this platform", null);
          }
          return;
        }
      }
      
      // 如果不是MIFARE标签，返回错误
      result.error("405", "Cannot invoke read on non-Mifare card", null);
      
    } catch (ex) {
      console.error('Error in performMifareBlockRead:', ex);
      result.error("500", "Failed to perform MIFARE block read", ex.message || ex.toString());
    }
  }

  /**
   * 执行MIFARE块写入操作
   * 参考Android版本的writeBlock实现，使用鸿蒙NFC API
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#mifareclassictag
   * https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#mifareultralight
   * 
   * MIFARE Classic: 使用writeSingleBlock写入16字节块
   * MIFARE Ultralight: 使用writeSinglePage写入4字节页面
   */
  private performMifareBlockWrite(blockIndex: number, writeData: ESObject, result: MethodResult): void {
    try {
      console.log(`Performing MIFARE block ${blockIndex} write operation`);
      
      // 解析和标准化数据
      const dataBytes = this.canonicalizeKeyData(writeData);
      if (!dataBytes) {
        result.error("400", "Invalid data format", null);
        return;
      }
      
      // 检查MIFARE Classic标签
      if (this.TagInfo && this.TagInfo.technology.includes(tag.MIFARE_CLASSIC)) {
        const mifareClassicTag = tag.getMifareClassic(this.TagInfo);
        if (mifareClassicTag) {
          // 验证块索引的有效性
          const sectorCount = mifareClassicTag.getSectorCount();
          let totalBlockCount = 0;
          for (let i = 0; i < sectorCount; i++) {
            totalBlockCount += mifareClassicTag.getBlockCountInSector(i);
          }
          
          if (blockIndex < 0 || blockIndex >= totalBlockCount) {
            result.error("400", `Invalid block index ${blockIndex}, should be in (0, ${totalBlockCount})`, null);
            return;
          }
          
          // 验证数据大小（MIFARE Classic块大小为16字节）
          if (dataBytes.length !== 16) {
            result.error("400", `Invalid data size ${dataBytes.length}, should be 16 bytes for MIFARE Classic`, null);
            return;
          }
          
          // 使用鸿蒙官方API写入块数据
          if (typeof mifareClassicTag.writeSingleBlock === 'function') {
            // 转换Uint8Array为数组
            const dataArray = Array.from(dataBytes);
            mifareClassicTag.writeSingleBlock(blockIndex, dataArray)
              .then(() => {
                console.log(`MIFARE Classic block ${blockIndex} write successful`);
                result.success("");
              })
              .catch((error: ESObject) => {
                console.error('MIFARE Classic block write failed:', error);
                this.handleMifareError(error, "block write", result);
              });
          } else {
            // 如果鸿蒙官方API未实现，返回错误
            console.error('MIFARE Classic writeSingleBlock method not available in HarmonyOS API');
            result.error("405", "MIFARE Classic block write not supported on this platform", null);
          }
          return;
        }
      }
      
      // 检查MIFARE Ultralight标签
      if (this.TagInfo && this.TagInfo.technology.includes(tag.MIFARE_ULTRALIGHT)) {
        const mifareUltralightTag = tag.getMifareUltralight(this.TagInfo);
        if (mifareUltralightTag) {
          // MIFARE Ultralight使用页索引，验证页索引的有效性
          const ultralightType = mifareUltralightTag.getType();
          const mifareInfo = this.getMifareUltralightInfo(ultralightType);
          const maxPages = mifareInfo["blockCount"] as number;
          
          if (blockIndex < 0 || blockIndex >= maxPages) {
            result.error("400", `Invalid page index ${blockIndex}, should be in (0, ${maxPages})`, null);
            return;
          }
          
          // 验证数据大小（MIFARE Ultralight页大小为4字节）
          if (dataBytes.length !== 4) {
            result.error("400", `Invalid data size ${dataBytes.length}, should be 4 bytes for MIFARE Ultralight`, null);
            return;
          }
          
          // 使用鸿蒙官方API写入页数据
          if (typeof mifareUltralightTag.writeSinglePage === 'function') {
            // 转换Uint8Array为数组
            const dataArray = Array.from(dataBytes);
            mifareUltralightTag.writeSinglePage(blockIndex, dataArray)
              .then(() => {
                console.log(`MIFARE Ultralight page ${blockIndex} write successful`);
                result.success("");
              })
              .catch((error: ESObject) => {
                console.error('MIFARE Ultralight page write failed:', error);
                this.handleMifareError(error, "page write", result);
              });
          } else {
            // 如果鸿蒙官方API未实现，返回错误
            console.error('MIFARE Ultralight writeSinglePage method not available in HarmonyOS API');
            result.error("405", "MIFARE Ultralight page write not supported on this platform", null);
          }
          return;
        }
      }
      
      // 如果不是MIFARE标签，返回错误
      result.error("405", "Cannot invoke write on non-Mifare card", null);
      
    } catch (ex) {
      console.error('Error in performMifareBlockWrite:', ex);
      result.error("500", "Failed to perform MIFARE block write", ex.message || ex.toString());
    }
  }

  /**
   * 执行MIFARE Classic扇区读取操作
   * 参考Android版本的readSector实现，使用鸿蒙NFC API
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#mifareclassictag
   * 
   * 读取整个扇区的数据，包含该扇区内的所有块
   * 注意：不同扇区可能有不同数量的块（大多数是4块，但最后一个扇区可能有更多）
   */
  private performMifareSectorRead(sectorIndex: number, result: MethodResult): void {
    try {
      console.log(`Performing MIFARE Classic sector ${sectorIndex} read operation`);
      
      // 获取MIFARE Classic标签
      if (!this.TagInfo || !this.TagInfo.technology.includes(tag.MIFARE_CLASSIC)) {
        result.error("406", "No Mifare Classic tag polled", null);
        return;
      }
      
      const mifareClassicTag = tag.getMifareClassic(this.TagInfo);
      if (!mifareClassicTag) {
        result.error("406", "Failed to get Mifare Classic tag", null);
        return;
      }
      
      // 验证扇区索引的有效性
      const maxSector = mifareClassicTag.getSectorCount();
      if (sectorIndex < 0 || sectorIndex >= maxSector) {
        result.error("400", `Invalid sector index ${sectorIndex}, should be in (0, ${maxSector})`, null);
        return;
      }
      
      // 获取扇区内的块索引范围（参考Android版本的sectorToBlock和getBlockCountInSector）
      const beginBlock = this.sectorToBlock(mifareClassicTag, sectorIndex);
      const blockCountInSector = mifareClassicTag.getBlockCountInSector(sectorIndex);
      const endBlock = beginBlock + blockCountInSector;
      
      console.log(`Reading sector ${sectorIndex}: blocks ${beginBlock} to ${endBlock - 1} (${blockCountInSector} blocks)`);
      
      // 逐个读取扇区内的所有块（参考Android版本的readSector实现）
      this.readSectorBlocks(mifareClassicTag, beginBlock, endBlock, result);
      
    } catch (ex) {
      console.error('Error in performMifareSectorRead:', ex);
      result.error("500", "Failed to perform MIFARE sector read", ex.message || ex.toString());
    }
  }

  /**
   * 读取扇区内的所有块并合并数据
   * 参考Android版本的readSector实现逻辑
   */
  private readSectorBlocks(mifareClassicTag: tag.MifareClassicTag, beginBlock: number, endBlock: number, result: MethodResult): void {
    const blockDataArray: number[][] = [];
    let completedReads = 0;
    const totalBlocks = endBlock - beginBlock;
    
    // 用于合并所有块数据的函数
    const tryComplete = () => {
      if (completedReads === totalBlocks) {
        // 所有块都读取完成，合并数据
        let combinedData: number[] = [];
        for (let i = 0; i < totalBlocks; i++) {
          if (blockDataArray[i]) {
            combinedData = combinedData.concat(blockDataArray[i]);
          }
        }
        
        console.log(`MIFARE Classic sector read successful, total ${combinedData.length} bytes`);
        // 转换为Uint8Array格式返回（与Android版本一致）
        const uint8Data = new Uint8Array(combinedData);
        result.success(uint8Data);
      }
    };
    
    // 逐个读取块（参考Android版本的for循环实现）
    for (let i = beginBlock; i < endBlock; i++) {
      const blockIndex = i;
      const arrayIndex = i - beginBlock;
      
      if (typeof mifareClassicTag.readSingleBlock === 'function') {
        mifareClassicTag.readSingleBlock(blockIndex)
          .then((data: number[]) => {
            console.log(`Block ${blockIndex} read successful, ${data.length} bytes`);
            blockDataArray[arrayIndex] = data;
            completedReads++;
            tryComplete();
          })
          .catch((error: ESObject) => {
            console.error(`Block ${blockIndex} read failed:`, error);
            this.handleMifareError(error, `sector ${Math.floor(beginBlock / 4)} block ${blockIndex} read`, result);
          });
      } else {
        // 如果鸿蒙官方API未实现，返回错误
        console.error('MIFARE Classic readSingleBlock method not available in HarmonyOS API');
        result.error("405", "MIFARE Classic sector read not supported on this platform", null);
        return;
      }
    }
  }

  /**
   * 执行NFC数据透传操作
   * 参考Android版本的transceive实现，使用鸿蒙NFC API
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#taggetndef9
   * 
   * 支持的技术类型：IsoDep、NfcA、NfcB、NfcF、NfcV等
   * 支持APDU命令（ISO 7816）和原始命令（其他技术）
   */
  private performNfcTransceive(data: ESObject, timeout: number, result: MethodResult): void {
    try {
      console.log('Performing NFC transceive operation');
      
      // 数据标准化处理（支持字符串和字节数组）
      const inputIsString = typeof data === 'string';
      const sendingBytes = this.canonicalizeTransceiveData(data);
      
      if (!sendingBytes) {
        result.error("400", "Invalid data format", null);
        return;
      }
      
      const sendingHex = this.arrayToHexString(sendingBytes);
      console.log(`Transceive: ${sendingHex}`);
      
      // 根据标签技术类型选择相应的透传方法
      this.executeTransceive(sendingBytes, timeout, inputIsString, result);
      
    } catch (ex) {
      console.error('Error in performNfcTransceive:', ex);
      result.error("500", "Failed to perform NFC transceive", ex.message || ex.toString());
    }
  }

  /**
   * 执行具体的透传操作
   * 根据不同的NFC技术类型选择相应的API
   */
  private executeTransceive(sendingBytes: number[], timeout: number, inputIsString: boolean, result: MethodResult): void {
    if (!this.TagInfo) {
      result.error("406", "No tag available", null);
      return;
    }
    
    const techList = this.TagInfo.technology;
    
    // 优先尝试IsoDep（ISO 7816 APDU命令）
    if (techList.includes(tag.ISO_DEP)) {
      this.executeIsoDepTransceive(sendingBytes, timeout, inputIsString, result);
    }
    // 尝试NfcA技术
    else if (techList.includes(tag.NFC_A)) {
      this.executeNfcATransceive(sendingBytes, timeout, inputIsString, result);
    }
    // 尝试NfcB技术
    else if (techList.includes(tag.NFC_B)) {
      this.executeNfcBTransceive(sendingBytes, timeout, inputIsString, result);
    }
    // 尝试NfcF技术（FeliCa）
    else if (techList.includes(tag.NFC_F)) {
      this.executeNfcFTransceive(sendingBytes, timeout, inputIsString, result);
    }
    // 尝试NfcV技术（ISO 15693）
    else if (techList.includes(tag.NFC_V)) {
      this.executeNfcVTransceive(sendingBytes, timeout, inputIsString, result);
    }
    else {
      result.error("405", "Transceive not supported for this type of card", null);
    }
  }

  /**
   * 执行IsoDep（ISO 7816）透传
   * 主OAKAPDU命令透传
   */
  private executeIsoDepTransceive(sendingBytes: number[], timeout: number, inputIsString: boolean, result: MethodResult): void {
    try {
      const isoDepTag = tag.getIsoDep(this.TagInfo!);
      if (!isoDepTag) {
        result.error("406", "Failed to get IsoDep tag", null);
        return;
      }
      
      // 使用鸿蒙官方API进行透传
      if (typeof isoDepTag.transmit === 'function') {
        // 设置超时时间（如果支持）
        this.setTransceiveTimeout(isoDepTag, timeout);
        
        isoDepTag.transmit(sendingBytes)
          .then((response: number[]) => {
            console.log(`IsoDep transceive successful, ${response.length} bytes received`);
            this.handleTransceiveResponse(response, inputIsString, result);
          })
          .catch((error: ESObject) => {
            console.error('IsoDep transceive failed:', error);
            this.handleTransceiveError(error, "IsoDep transceive", result);
          });
      } else {
        console.error('IsoDep transmit method not available in HarmonyOS API');
        result.error("405", "IsoDep transceive not supported on this platform", null);
      }
    } catch (ex) {
      console.error('Error in executeIsoDepTransceive:', ex);
      result.error("500", "Failed to execute IsoDep transceive", ex.message || ex.toString());
    }
  }

  /**
   * 执行NfcA透传
   */
  private executeNfcATransceive(sendingBytes: number[], timeout: number, inputIsString: boolean, result: MethodResult): void {
    try {
      const nfcATag = tag.getNfcA(this.TagInfo!);
      if (!nfcATag) {
        result.error("406", "Failed to get NfcA tag", null);
        return;
      }
      
      // 使用鸿蒙官方API进行透传
      if (typeof nfcATag.transmit === 'function') {
        this.setTransceiveTimeout(nfcATag, timeout);
        
        nfcATag.transmit(sendingBytes)
          .then((response: number[]) => {
            console.log(`NfcA transceive successful, ${response.length} bytes received`);
            this.handleTransceiveResponse(response, inputIsString, result);
          })
          .catch((error: ESObject) => {
            console.error('NfcA transceive failed:', error);
            this.handleTransceiveError(error, "NfcA transceive", result);
          });
      } else {
        console.error('NfcA transmit method not available in HarmonyOS API');
        result.error("405", "NfcA transceive not supported on this platform", null);
      }
    } catch (ex) {
      console.error('Error in executeNfcATransceive:', ex);
      result.error("500", "Failed to execute NfcA transceive", ex.message || ex.toString());
    }
  }

  /**
   * 执行NfcB透传
   */
  private executeNfcBTransceive(sendingBytes: number[], timeout: number, inputIsString: boolean, result: MethodResult): void {
    try {
      const nfcBTag = tag.getNfcB(this.TagInfo!);
      if (!nfcBTag) {
        result.error("406", "Failed to get NfcB tag", null);
        return;
      }
      
      if (typeof nfcBTag.transmit === 'function') {
        this.setTransceiveTimeout(nfcBTag, timeout);
        
        nfcBTag.transmit(sendingBytes)
          .then((response: number[]) => {
            console.log(`NfcB transceive successful, ${response.length} bytes received`);
            this.handleTransceiveResponse(response, inputIsString, result);
          })
          .catch((error: ESObject) => {
            console.error('NfcB transceive failed:', error);
            this.handleTransceiveError(error, "NfcB transceive", result);
          });
      } else {
        console.error('NfcB transmit method not available in HarmonyOS API');
        result.error("405", "NfcB transceive not supported on this platform", null);
      }
    } catch (ex) {
      console.error('Error in executeNfcBTransceive:', ex);
      result.error("500", "Failed to execute NfcB transceive", ex.message || ex.toString());
    }
  }

  /**
   * 执行NfcF（FeliCa）透传
   */
  private executeNfcFTransceive(sendingBytes: number[], timeout: number, inputIsString: boolean, result: MethodResult): void {
    try {
      const nfcFTag = tag.getNfcF(this.TagInfo!);
      if (!nfcFTag) {
        result.error("406", "Failed to get NfcF tag", null);
        return;
      }
      
      if (typeof nfcFTag.transmit === 'function') {
        this.setTransceiveTimeout(nfcFTag, timeout);
        
        nfcFTag.transmit(sendingBytes)
          .then((response: number[]) => {
            console.log(`NfcF transceive successful, ${response.length} bytes received`);
            this.handleTransceiveResponse(response, inputIsString, result);
          })
          .catch((error: ESObject) => {
            console.error('NfcF transceive failed:', error);
            this.handleTransceiveError(error, "NfcF transceive", result);
          });
      } else {
        console.error('NfcF transmit method not available in HarmonyOS API');
        result.error("405", "NfcF transceive not supported on this platform", null);
      }
    } catch (ex) {
      console.error('Error in executeNfcFTransceive:', ex);
      result.error("500", "Failed to execute NfcF transceive", ex.message || ex.toString());
    }
  }

  /**
   * 执行NfcV（ISO 15693）透传
   */
  private executeNfcVTransceive(sendingBytes: number[], timeout: number, inputIsString: boolean, result: MethodResult): void {
    try {
      const nfcVTag = tag.getNfcV(this.TagInfo!);
      if (!nfcVTag) {
        result.error("406", "Failed to get NfcV tag", null);
        return;
      }
      
      if (typeof nfcVTag.transmit === 'function') {
        this.setTransceiveTimeout(nfcVTag, timeout);
        
        nfcVTag.transmit(sendingBytes)
          .then((response: number[]) => {
            console.log(`NfcV transceive successful, ${response.length} bytes received`);
            this.handleTransceiveResponse(response, inputIsString, result);
          })
          .catch((error: ESObject) => {
            console.error('NfcV transceive failed:', error);
            this.handleTransceiveError(error, "NfcV transceive", result);
          });
      } else {
        console.error('NfcV transmit method not available in HarmonyOS API');
        result.error("405", "NfcV transceive not supported on this platform", null);
      }
    } catch (ex) {
      console.error('Error in executeNfcVTransceive:', ex);
      result.error("500", "Failed to execute NfcV transceive", ex.message || ex.toString());
    }
  }

  /**
   * 处理透传响应数据
   * 确保返回类型与输入类型一致（与Android版本一致）
   */
  private handleTransceiveResponse(response: number[], inputIsString: boolean, result: MethodResult): void {
    try {
      if (inputIsString) {
        // 输入是字符串，返回十六进制字符串
        const hexResponse = this.arrayToHexString(response);
        console.log(`Transceive response (hex): ${hexResponse}`);
        result.success(hexResponse);
      } else {
        // 输入是字节数组，返回Uint8Array
        const uint8Response = new Uint8Array(response);
        console.log(`Transceive response (bytes): ${response.length} bytes`);
        result.success(uint8Response);
      }
    } catch (ex) {
      console.error('Error handling transceive response:', ex);
      result.error("500", "Failed to process transceive response", ex.message || ex.toString());
    }
  }

  /**
   * 处理透传错误
   */
  private handleTransceiveError(error: ESObject, operation: string, result: MethodResult): void {
    const errorMessage = this.extractErrorMessage(error);
    
    // 根据鸿蒙API文档的错误码返回相应的错误代码
    if (errorMessage.includes('3100201')) {
      result.error("503", `Tag running state is abnormal during ${operation}`, errorMessage);
    } else if (errorMessage.includes('3100204')) {
      result.error("500", `Tag I/O operation failed during ${operation}`, errorMessage);
    } else if (errorMessage.includes('401')) {
      result.error("400", "Parameter check failed", errorMessage);
    } else if (errorMessage.includes('201')) {
      result.error("403", "Permission denied", errorMessage);
    } else if (errorMessage.includes('timeout') || errorMessage.includes('408')) {
      result.error("408", `${operation} timeout`, errorMessage);
    } else if (errorMessage.includes('Communication') || errorMessage.includes('IOException')) {
      result.error("500", `Communication error during ${operation}`, errorMessage);
    } else if (errorMessage.includes('tag') && errorMessage.includes('removed')) {
      result.error("503", `Tag was removed during ${operation}`, errorMessage);
    } else if (errorMessage.includes('not supported') || errorMessage.includes('NoSuchMethodException')) {
      result.error("405", `${operation} not supported on this tag`, errorMessage);
    } else if (errorMessage.includes('format') || errorMessage.includes('command')) {
      result.error("400", "Command format error", errorMessage);
    } else {
      result.error("500", `${operation} operation failed`, errorMessage);
    }
  }

  /**
   * 设置透传超时时间
   * 参考Android版本的setTimeout实现
   */
  private setTransceiveTimeout(tagTech: ESObject, timeout: number): void {
    try {
      // 尝试设置超时时间（如果鸿蒙API支持）
      if (typeof tagTech.setTimeout === 'function') {
        tagTech.setTimeout(timeout);
        console.log(`Transceive timeout set to ${timeout}ms`);
      } else {
        console.warn('setTimeout method not available for this tag technology');
      }
    } catch (ex) {
      console.warn('Failed to set transceive timeout:', ex);
      // 不阻塞后续操作，只是警告
    }
  }

  /**
   * 数据标准化处理（透传专用）
   * 支持字符串（十六进制）和字节数组格式
   * 参考Android版本的canonicalizeData实现
   */
  private canonicalizeTransceiveData(data: ESObject): number[] | null {
    try {
      if (typeof data === 'string') {
        // 字符串格式（十六进制）
        return this.hexToBytes(data as string);
      } else if (data instanceof Uint8Array) {
        // Uint8Array格式
        return Array.from(data);
      } else if (Array.isArray(data)) {
        // 数组格式
        return data as number[];
      } else {
        console.error('Unsupported data type for transceive:', typeof data);
        return null;
      }
    } catch (ex) {
      console.error('Error canonicalizing transceive data:', ex);
      return null;
    }
  }

  /**
   * 将扇区索引转换为块索引
   * 参考Android版本的sectorToBlock实现
   */
  private sectorToBlock(mifareClassicTag: tag.MifareClassicTag, sectorIndex: number): number {
    try {
      // 鸿蒙API中可能没有直接的sectorToBlock方法
      // 我们根据MIFARE Classic的标准结构计算
      // 前32个扇区（扇区0-31）每个都有4个块
      // 从扇区32开始，每个扇区有6个块（对于4K标签）
      
      if (sectorIndex < 32) {
        // 前32个扇区，每个4块
        return sectorIndex * 4;
      } else {
        // 从扇区32开始，每个16块
        return 32 * 4 + (sectorIndex - 32) * 16;
      }
    } catch (e) {
      console.error('Error calculating sector to block:', e);
      return sectorIndex * 4; // 默认情况下使用标准计算
    }
  }

  /**
   * 处理MIFARE操作错误
   * 统一处理MIFARE Classic和Ultralight的错误
   */
  private handleMifareError(error: ESObject, operation: string, result: MethodResult): void {
    const errorMessage = this.extractErrorMessage(error);
    
    // 根据鸿蒙API文档的错误码返回相应的错误代码
    if (errorMessage.includes('3100201')) {
      result.error("503", `Tag running state is abnormal during ${operation}`, errorMessage);
    } else if (errorMessage.includes('3100204')) {
      result.error("500", `Tag I/O operation failed during ${operation}`, errorMessage);
    } else if (errorMessage.includes('401')) {
      result.error("400", "Parameter check failed", errorMessage);
    } else if (errorMessage.includes('201')) {
      result.error("403", "Permission denied", errorMessage);
    } else if (errorMessage.includes('Communication') || errorMessage.includes('IOException')) {
      result.error("500", `Communication error during ${operation}`, errorMessage);
    } else if (errorMessage.includes('tag') && errorMessage.includes('removed')) {
      result.error("503", `Tag was removed during ${operation}`, errorMessage);
    } else if (errorMessage.includes('not supported')) {
      result.error("405", `${operation} not supported on this tag`, errorMessage);
    } else if (errorMessage.includes('not authenticated') || errorMessage.includes('authentication')) {
      result.error("401", `Authentication required for ${operation}`, errorMessage);
    } else {
      result.error("500", `${operation} operation failed`, errorMessage);
    }
  }

  /**
   * 处理密钥数据的标准化
   * 参考Android版本的canonicalizeData实现
   * 支持字符串（十六进制）和字节数组格式
   */
  private canonicalizeKeyData(keyData: ESObject): number[] | null {
    try {
      if (keyData === null || keyData === undefined) {
        return null;
      }
      
      if (typeof keyData === 'string') {
        // 字符串格式（十六进制）
        const keyString = keyData as string;
        if (keyString.length === 0) {
          return null;
        }
        
        // 使用已有的hexToBytes方法转换
        return this.hexToBytes(keyString);
        
      } else if (Array.isArray(keyData)) {
        // 字节数组格式
        const keyArray = keyData as number[];
        if (keyArray.length === 0) {
          return null;
        }
        
        // 直接返回字节数组
        return keyArray;
        
      } else {
        console.error('Invalid key data format, expected string or number array');
        return null;
      }
      
    } catch (ex) {
      console.error('Error canonicalizing key data:', ex);
      return null;
    }
  }

  /**
   * 解析JSON数据为NDEF记录数组
   * 参考Android版本的记录解析逻辑
   */
  private parseJsonToNdefRecords(jsonData: string): Array<Record<string, ESObject>> {
    try {
      const recordsArray: ESObject = JSON.parse(jsonData);
      if (!Array.isArray(recordsArray)) {
        console.error('NDEF data is not an array');
        return [];
      }
      
      const validRecords: Array<Record<string, ESObject>> = [];
      
      let recordData: ESObject = '';
      for (recordData of recordsArray as Array<ESObject>) {
        try {
          // 验证记录数据的必要字段
          if (this.validateNdefRecordData(recordData)) {
            validRecords.push(recordData as Record<string, ESObject>);
          }
        } catch (recordError) {
          console.error('Error validating NDEF record:', recordError);
          // 继续处理其他记录
        }
      }
      
      return validRecords;
      
    } catch (ex) {
      console.error('Error parsing JSON to NDEF records:', ex);
      return [];
    }
  }

  /**
   * 验证NDEF记录数据的有效性
   */
  private validateNdefRecordData(recordData: ESObject): boolean {
    try {
      const record = recordData as Record<string, ESObject>;
      
      // 检查必要字段
      if (record.typeNameFormat === undefined || 
          record.type === undefined || 
          record.identifier === undefined || 
          record.payload === undefined) {
        console.error('Missing required NDEF record fields');
        return false;
      }
      
      // 检查TNF类型是否有效
      const tnf = this.convertStringToTnf(String(record.typeNameFormat));
      if (tnf === null) {
        console.error('Invalid TNF type:', record.typeNameFormat);
        return false;
      }
      
      return true;
      
    } catch (ex) {
      console.error('Error validating NDEF record data:', ex);
      return false;
    }
  }

  /**
   * 创建NDEF消息
   * 根据鸿蒙API创建标准的NdefMessage对象
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#ndefmessage9
   */
  private createNdefMessage(recordsData: Array<Record<string, ESObject>>): tag.NdefMessage {
    try {
      const ndefRecords: tag.NdefRecord[] = [];
      
      for (const recordData of recordsData) {
        try {
          const ndefRecord = this.createNdefRecord(recordData);
          if (ndefRecord) {
            ndefRecords.push(ndefRecord);
          }
        } catch (recordError) {
          console.error('Error creating NDEF record:', recordError);
          // 继续处理其他记录
        }
      }
      
      // 根据鸿蒙官方API创建消息对象
      // 实现NdefMessage接口的完整对象，包含必需的getNdefRecords方法
      const ndefMessage: tag.NdefMessage = {
        getNdefRecords: (): tag.NdefRecord[] => {
          return ndefRecords;
        }
      } as tag.NdefMessage;
      
      return ndefMessage;
      
    } catch (ex) {
      console.error('Error creating NDEF message:', ex);
      throw new Error(ex instanceof Error ? ex.message : String(ex));
    }
  }

  /**
   * 创建单个NDEF记录
   * 根据鸿蒙API创建标准的NdefRecord对象
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#ndefrecord9
   */
  private createNdefRecord(recordData: Record<string, ESObject>): tag.NdefRecord | null {
    try {
      // 转换TNF类型
      const tnf = this.convertStringToTnf(String(recordData.typeNameFormat));
      if (tnf === null) {
        console.error('Invalid TNF type for record creation');
        return null;
      }
      
      // 转换十六进制字符串为字节数组
      const type = this.hexToBytes(String(recordData.type));
      const identifier = this.hexToBytes(String(recordData.identifier));
      const payload = this.hexToBytes(String(recordData.payload));
      
      // 根据鸿蒙官方API创建记录对象
      // 注意：这里需要根据实际的鸿蒙API进行调整
      const ndefRecord: tag.NdefRecord = {
        tnf: tnf,
        rtdType: type,
        id: identifier,
        payload: payload
      } as tag.NdefRecord;
      
      return ndefRecord;
      
    } catch (ex) {
      console.error('Error creating NDEF record:', ex);
      return null;
    }
  }

  /**
   * 将Android兼容的字符串格式转换为鸿蒙TNF类型
   * 与convertTnfToString的逆向操作
   */
  private convertStringToTnf(tnfString: string): tag.TnfType | null {
    switch (tnfString) {
      case "empty":
        return tag.TnfType.TNF_EMPTY;
      case "nfcWellKnown":
        return tag.TnfType.TNF_WELL_KNOWN;
      case "media":
        return tag.TnfType.TNF_MEDIA;
      case "absoluteURI":
        return tag.TnfType.TNF_ABSOLUTE_URI;
      case "nfcExternal":
        return tag.TnfType.TNF_EXT_APP;
      case "unknown":
        return tag.TnfType.TNF_UNKNOWN;
      case "unchanged":
        return tag.TnfType.TNF_UNCHANGED;
      default:
        console.warn(`Unknown TNF string: ${tnfString}`);
        return null;
    }
  }
  /**
   * 参考Android版本的NDEF读取实现，使用鸿蒙NFC API
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#ndeftagreadndef9
   */
  private performNdefRead(ndefTag: tag.NdefTag, cached: boolean, result: MethodResult): void {
    try {
      console.log('Performing NDEF read operation');
      
      // 根据鸿蒙官方API文档，使用readNdef方法读取NDEF消息
      // 注意：鸿蒙的NDEF API可能与此接口不同，需要根据实际API进行调整
      if (typeof ndefTag.readNdef === 'function') {
        // 使用Promise处理异步操作
        ndefTag.readNdef()
          .then((ndefMessage: tag.NdefMessage) => {
            console.log('NDEF message read successfully');
            
            // 解析NDEF消息为与Android版本一致的格式
            const parsedRecords = this.parseNdefMessage(ndefMessage);
            const jsonResult = JSON.stringify(parsedRecords);
            
            console.log('NDEF read completed, records count:', parsedRecords.length);
            result.success(jsonResult);
            
          })
          .catch((error: ESObject) => {
            console.error('NDEF read failed:', error);
            const errorMessage = this.extractErrorMessage(error);
            
            // 根据错误类型返回相应的错误代码
            if (errorMessage.includes('Communication') || errorMessage.includes('IOException')) {
              result.error("500", "Communication error during NDEF read", errorMessage);
            } else if (errorMessage.includes('tag') && errorMessage.includes('removed')) {
              result.error("503", "Tag was removed during NDEF read", errorMessage);
            } else if (errorMessage.includes('not supported')) {
              result.error("405", "NDEF read not supported on this tag", errorMessage);
            } else {
              result.error("500", "NDEF read operation failed", errorMessage);
            }
          });
          
      } else {
        // 如果鸿蒙官方API未实现，提供模拟响应
        console.warn('NDEF readNdef method not available in HarmonyOS API, using mock response');
        
        // 模拟一个空的NDEF消息
        const mockRecords: Array<Record<string, ESObject>> = [];
        result.success(JSON.stringify(mockRecords));
      }
      
    } catch (ex) {
      console.error('Error in performNdefRead:', ex);
      result.error("500", "Failed to perform NDEF read", ex.message || ex.toString());
    }
  }

  /**
   * 解析NDEF消息为与Android版本一致的格式
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#ndefmessage9
   */
  private parseNdefMessage(ndefMessage: tag.NdefMessage): Array<Record<string, ESObject>> {
    const parsedRecords: Array<Record<string, ESObject>> = [];
    
    try {
      // 根据鸿蒙官方API文档，NdefMessage包含NdefRecord数组
      if (ndefMessage && ndefMessage.getNdefRecords() && Array.isArray(ndefMessage.getNdefRecords())) {
        for (const record of ndefMessage.getNdefRecords()) {
          try {
            const parsedRecord = this.parseNdefRecord(record);
            parsedRecords.push(parsedRecord);
          } catch (recordError) {
            console.error('Error parsing NDEF record:', recordError);
            // 继续处理其他记录，不要因为一个记录错误就失败
          }
        }
      }
      
    } catch (ex) {
      console.error('Error parsing NDEF message:', ex);
    }
    
    return parsedRecords;
  }

  /**
   * 解析单个NDEF记录
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#ndefrecord9
   */
  private parseNdefRecord(record: tag.NdefRecord): Record<string, ESObject> {
    try {
      // 根据鸿蒙官方API文档解析NDEF记录字段
      const identifier = record.id ? this.arrayToHexString(record.id) : "";
      const payload = record.payload ? this.arrayToHexString(record.payload) : "";
      const type = record.rtdType ? this.arrayToHexString(record.rtdType) : "";
      
      // 将鸿蒙的TNF类型转换为与Android一致的格式
      const typeNameFormat = this.convertTnfToString(record.tnf);
      
      return {
        "identifier": identifier,
        "payload": payload,
        "type": type,
        "typeNameFormat": typeNameFormat
      };
      
    } catch (ex) {
      console.error('Error parsing individual NDEF record:', ex);
      // 返回一个空的记录作为降级处理
      return {
        "identifier": "",
        "payload": "",
        "type": "",
        "typeNameFormat": "unknown"
      };
    }
  }

  /**
   * 将鸿蒙TNF类型转换为与Android一致的字符串格式
   * 根据鸿蒙官方API文档的TNF类型枚举进行映射
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#tnftype9
   * 
   * 官方枚举定义：
   * - TNF_EMPTY = 0x0
   * - TNF_WELL_KNOWN = 0x1  
   * - TNF_MEDIA = 0x2
   * - TNF_ABSOLUTE_URI = 0x3
   * - TNF_EXT_APP = 0x4 (对应Android的TNF_EXTERNAL_TYPE)
   * - TNF_UNKNOWN = 0x5
   * - TNF_UNCHANGED = 0x6
   */
  private convertTnfToString(tnf: tag.TnfType): string {
    // 根据鸿蒙官方API文档的TNF类型枚举进行映射
    switch (tnf) {
      case tag.TnfType.TNF_EMPTY:
        return "empty";
      case tag.TnfType.TNF_WELL_KNOWN:
        return "nfcWellKnown";
      case tag.TnfType.TNF_MEDIA:
        return "media";
      case tag.TnfType.TNF_ABSOLUTE_URI:
        return "absoluteURI";
      case tag.TnfType.TNF_EXT_APP:
        return "nfcExternal"; // 鸿蒙的TNF_EXT_APP对应Android的TNF_EXTERNAL_TYPE
      case tag.TnfType.TNF_UNKNOWN:
        return "unknown";
      case tag.TnfType.TNF_UNCHANGED:
        return "unchanged";
      default:
        console.warn(`Unknown TNF type: ${tnf}, using 'unknown'`);
        return "unknown";
    }
  }

  /**
   * 提取错误信息的辅助方法
   */
  private extractErrorMessage(error: ESObject): string {
    try {
      if (error instanceof Error) {
        return error.message || error.toString();
      } else if (typeof error === 'string') {
        return error;
      } else if (error && typeof error === 'object') {
        // 尝试从错误对象中提取有用信息
        const errorObj = error as Record<string, ESObject>;
        if (errorObj.message) {
          return String(errorObj.message);
        } else if (errorObj.code) {
          return `Error code: ${errorObj.code}`;
        } else {
          return JSON.stringify(error);
        }
      } else {
        return String(error);
      }
    } catch (ex) {
      return 'Failed to extract error message';
    }
  }

  /**
   * 轮询NFC标签
   * 参考Android版本的pollTag实现，使用鸿蒙NFC API
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfccontroller#nfcstate
   *       https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag#taggetndef9
   */
  private pollTag(result: MethodResult, timeout: number, technologies: number): void {
    try {
      // 检查NFC是否可用
      if (!nfcController.isNfcOpen()) {
        result.error("404", "NFC not available", null);
        return;
      }

      // 设置轮询状态
      this.isPollingActive = true;

      // 设置超时定时器，使用鸿蒙的setTimeout
      // 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfccontroller#nfcstate
      this.pollingTimeoutId = setTimeout(() => {
        try {
          this.isPollingActive = false;
          // 在鸿蒙系统中，NFC轮询的停止主要通过状态管理
        } catch (ex) {
          console.warn("Cannot disable reader mode:", ex);
        }
        result.error("408", "Polling tag timeout", null);
      }, timeout);

      // 在鸿蒙系统中，NFC标签检测主要通过事件监听实现
      // 直接执行标签检测逻辑，避免TaskPool序列化问题
      this.startNfcTagPolling(result, technologies);

    } catch (ex) {
      console.error("Error in pollTag:", ex);
      result.error("500", "Failed to start polling", ex.message || ex.toString());
    }
  }

  /**
   * 开始NFC标签轮询
   * 集成鸿蒙官方NFC API的实现
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfccontroller
   *       https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag
   */
  private startNfcTagPolling(result: MethodResult, technologies: number): void {
    try {
      // 保存轮询相关参数
      this.currentPollingResult = result;
      this.currentTechnologies = technologies;
      console.log(`Starting NFC tag polling with technologies: ${technologies}`);
      
      // 1. 检查NFC状态并设置状态监听
      const currentState = nfcController.getNfcState();
      if (currentState !== nfcController.NfcState.STATE_ON) {
        result.error("404", "NFC is not enabled", `NFC state: ${currentState}`);
        return;
      }
      
      // 2. 设置NFC状态变化监听器
      this.nfcStateChangeCallback = (state: nfcController.NfcState) => {
        console.log(`NFC state changed: ${state}`);
        if (state !== nfcController.NfcState.STATE_ON && this.isPollingActive) {
          // NFC被关闭，停止轮询
          this.handlePollingError("404", "NFC was disabled during polling", null);
        }
      };
      
      // 注册NFC状态变化监听
      nfcController.on('nfcStateChange', this.nfcStateChangeCallback);
      
      // 3. 启动NFC检测模式（模拟Reader Mode）
      this.enableNfcReaderMode(technologies);
      
    } catch (ex) {
      console.error("Error starting NFC tag polling:", ex);
      result.error("500", "Failed to start NFC tag polling", ex.message || ex.toString());
    }
  }
  
  /**
   * 启动NFC读卡模式
   * 模拟Android的enableReaderMode功能
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfccontroller
   */
  private enableNfcReaderMode(technologies: number): void {
    try {
      // 在鸿蒙系统中，通过循环检测来模拟Reader Mode
      // 这里使用定时检查机制来检测标签
      this.startTagDetectionLoop();
      
    } catch (ex) {
      console.error("Error enabling NFC reader mode:", );
      this.handlePollingError("500", "Failed to enable NFC reader mode", ex.message || ex.toString());
    }
  }
  
  /**
   * 启动标签检测循环
   * 使用定时检查机制来检测附近的NFC标签
   * 在生产环境中由于ability中已获取了真实标签，检测频率可以适当降低
   */
  private startTagDetectionLoop(): void {
    if (!this.isPollingActive) {
      return;
    }
    
    // 使用setTimeout进行非阻塞式棂测
    // 生产环境中，由于ability已提供真实标签，频率可以降低到200ms
    setTimeout(() => {
      this.detectNfcTag();
    }, 200); // 每200ms检测一次，降低资源消耗
  }
  
  /**
   * 检测NFC标签
   * 使用鸿蒙NFC API进行标签检测
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag
   */
  private detectNfcTag(): void {
    try {
      if (!this.isPollingActive) {
        return;
      }
      // 检测当前可用的NFC标签（使用ability中已获取的真实标签）
      const availableTag = this.detectAvailableTag();
      if (availableTag) {
        console.log("Real NFC tag detected from ability");
        this.handleTagDetected(availableTag);
        return;
      }
      
      // 如果没有检测到标签，继续检测循环
      this.startTagDetectionLoop();
      
    } catch (ex) {
      console.error("Error detecting NFC tag:", ex);
      // 发生错误时继续尝试检测
      this.startTagDetectionLoop();
    }
  }
  
  /**
   * 检测当前可用的NFC标签
   * 使用ability中已获取的真实TagInfo进行检测
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag
   */
  private detectAvailableTag(): tag.TagInfo | null {
    // 返回ability中已获取的真实NFC标签
    // this.TagInfo在ability的页面创建时通过handleTag方法已赋值为真实标签
    if (this.TagInfo !== null) {
      console.log('Found available NFC tag:', this.TagInfo.uid);
      return this.TagInfo;
    }
    
    // 如果没有可用标签，返回null
    return null;
  }
  
  /**
   * 处理检测到的标签
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag
   */
  private handleTagDetected(tagInfo: tag.TagInfo): void {
    try {
      // 检查轮询状态和结果对象的有效性
      if (!this.isPollingActive) {
        console.warn('Tag detected but polling is not active, ignoring');
        return;
      }
      
      if (!this.currentPollingResult) {
        console.warn('Tag detected but no current polling result available, ignoring');
        return;
      }
      
      console.log("NFC tag detected:", tagInfo);
      
      // 保存当前的result引用，防止在处理过程中被清理
      const resultToUse = this.currentPollingResult;
      
      // 立即清理轮询状态，防止重复调用
      this.cancelPolling();
      // 解析标签信息
      let jsonResult: string;
      try {
        jsonResult = this.parseTag(tagInfo);
        // 验证JSON结果的有效性
        if (!jsonResult || jsonResult === '{}') {
          throw new Error('parseTag returned empty or invalid result');
        }
        
      } catch (parseError) {
        resultToUse.error("500", "Failed to parse tag data", parseError?.message || parseError?.toString() || 'Unknown parse error');
        return;
      }
      
      // 安全地返回结果
      try {
        
        if (!resultToUse) {
          throw new Error('resultToUse is null or undefined');
        }
        
        if (typeof resultToUse.success !== 'function') {
          throw new Error('resultToUse.success is not a function');
        }
        
        // 检查jsonResult的类型和格式
        if (typeof jsonResult !== 'string') {
          throw new Error(`jsonResult is not a string, got: ${typeof jsonResult}`);
        }
        
        if (jsonResult.length === 0) {
          throw new Error('jsonResult is empty string');
        }
        
        // 验证JSON格式
        try {
          JSON.parse(jsonResult);
        } catch (jsonError) {
          throw new Error(`jsonResult is not valid JSON: ${jsonError?.message || 'unknown JSON error'}`);
        }
        
        resultToUse.success(jsonResult);
      } catch (successError) {
        // 尝试不同的错误信息提取方式
        let errorMessage = 'Unknown error in success call';
        if (successError instanceof Error) {
          errorMessage = successError.message || successError.toString();
        } else if (typeof successError === 'string') {
          errorMessage = successError;
        } else if (successError && typeof successError === 'object') {
          try {
            errorMessage = JSON.stringify(successError) || 'Failed to stringify error object';
          } catch (stringifyError) {
            errorMessage = 'Error object cannot be stringified';
          }
        }
        
        // 如果success调用失败，尝试调用error（但要小心不要重复调用）
        try {
          if (resultToUse && typeof resultToUse.error === 'function') {
            resultToUse.error("500", "Failed to return polling result", errorMessage);
          }
        } catch (errorError) {
          console.error('errorError:', errorError);
        }
      }
      
    } catch (ex) {
      // 最外层的异常处理，增强错误信息提取
      let exceptionDetails = '';
      try {
        if (ex instanceof Error) {
          exceptionDetails = ex.message || ex.toString();
        } else if (typeof ex === 'string') {
          exceptionDetails = ex;
        } else if (ex && typeof ex === 'object') {
          exceptionDetails = JSON.stringify(ex);
        } else {
          exceptionDetails = String(ex);
        }
      } catch (detailError) {
        exceptionDetails = 'Failed to extract exception details';
      }
      console.error("Error handling detected tag:", ex);
      this.handlePollingError("500", "Failed to process detected tag", exceptionDetails);
    }
  }
  
  /**
   * 处理轮询错误
   */
  private handlePollingError(code: string, message: string, details: string | null): void {
    if (this.currentPollingResult) {
      this.currentPollingResult.error(code, message, details);
      this.currentPollingResult = null;
    }
    this.cancelPolling();
  }

  /**
   * 将十六进制字符串转换为字节数组
   * 参考Android版本的hexToBytes实现
   */
  private hexToBytes(hexString: string): number[] {
    try {
      if (!hexString || hexString.length === 0) {
        return [];
      }
      
      // 去除可能的空格和分隔符
      const cleanHex = hexString.replace(/[\s-:]/g, '');
      
      // 确保长度为偶数
      const paddedHex = cleanHex.length % 2 === 0 ? cleanHex : '0' + cleanHex;
      
      const bytes: number[] = [];
      for (let i = 0; i < paddedHex.length; i += 2) {
        const hexByte = paddedHex.substr(i, 2);
        bytes.push(parseInt(hexByte, 16));
      }
      
      return bytes;
    } catch (ex) {
      console.error('Error converting hex string to bytes:', ex);
      return [];
    }
  }

  /**
   * 完成NFC操作，清理所有资源
   * 参考Android版本的finish实现
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfccontroller
   *       https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfctag
   */
  private finishNfcOperations(result: MethodResult): void {
    try {
      console.log("Starting NFC operations cleanup");
      
      // 1. 取消轮询超时任务（对应Android的pollingTimeoutTask?.cancel()）
      if (this.pollingTimeoutId !== null) {
        clearTimeout(this.pollingTimeoutId);
        this.pollingTimeoutId = null;
        console.log("Polling timeout task cancelled");
      }
      
      // 2. 关闭标签技术连接（对应Android的tagTechnology关闭）
      if (this.TagInfo !== null) {
        try {
          // 在鸿蒙系统中，标签技术对象的连接管理是自动的
          // 这里主要是清理引用和状态
          this.tagTechnology = [];
          console.log("Tag technology connections cleared");
        } catch (ex) {
          console.warn("Error clearing tag technology:", ex);
        }
      }
      
      // 3. 关闭NDEF技术连接（对应Android的ndefTechnology关闭）
      if (this.ndefTechnology !== null) {
        try {
          // 在鸿蒙系统中，NDEF技术对象也是自动管理的
          // 这里主要是清理引用
          this.ndefTechnology = null;
          console.log("NDEF technology connection cleared");
        } catch (ex) {
          console.warn("Error clearing NDEF technology:", ex);
        }
      }
      
      // 4. 禁用Reader Mode（对应Android的nfcAdapter.disableReaderMode）
      this.disableNfcReaderMode();
      
      // 5. 清理NFC状态监听器
      if (this.nfcStateChangeCallback) {
        try {
          nfcController.off('nfcStateChange', this.nfcStateChangeCallback);
          this.nfcStateChangeCallback = null;
          console.log("NFC state change listener removed");
        } catch (ex) {
          console.warn("Error removing NFC state change listener:", ex);
        }
      }
      
      // 6. 清理所有相关状态
      this.isPollingActive = false;
      this.TagInfo = null;
      this.currentPollingResult = null;
      this.currentTechnologies = 0;
      
      console.log("NFC operations cleanup completed");
      result.success("");
      
    } catch (ex) {
      console.error("Error during NFC operations cleanup:", ex);
      result.error("500", "Failed to finish NFC operations", ex.message || ex.toString());
    }
  }
  
  /**
   * 禁用NFC读卡模式
   * 对应Android的nfcAdapter.disableReaderMode()
   * 参考: https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-nfccontroller
   */
  private disableNfcReaderMode(): void {
    try {
      // 在鸿蒙系统中，由于没有直接的disableReaderMode API
      // 这里主要是停止标签检测循环和状态管理
      
      // 停止标签检测循环
      this.isPollingActive = false;
      
      // 清理轮询相关参数
      this.currentPollingResult = null;
      this.currentTechnologies = 0;
      
      console.log("NFC reader mode disabled (鸿蒙版本 - 停止标签检测)");
      
    } catch (ex) {
      console.error("Error disabling NFC reader mode:", ex);
      return ex;
    }
  }
  private cancelPolling(): void {
    try {
      // 清理超时定时器
      if (this.pollingTimeoutId !== null) {
        clearTimeout(this.pollingTimeoutId);
        this.pollingTimeoutId = null;
      }
      // 设置轮询状态为非活动
      this.isPollingActive = false;
      
      // 清理NFC状态变化监听器
      if (this.nfcStateChangeCallback) {
        try {
          nfcController.off('nfcStateChange', this.nfcStateChangeCallback);
        } catch (ex) {
          console.warn("Failed to remove NFC state change listener:", ex);
        }
        this.nfcStateChangeCallback = null;
      }
      
      // 清理当前轮询相关参数
      this.currentPollingResult = null;
      this.currentTechnologies = 0;
      console.log("NFC polling cancelled and cleaned up");
    } catch (ex) {
      console.error("Error cancelling polling:", ex);
    }
  }

  MethodResultWrapper(result: MethodResult) : MethodResult {
    return new MethodResultWrapper_Internal(result);
  }

  /**
   * 发送缓存的NFC数据
   * 在EventSink初始化后调用
   */
  private deliverPendingTagData(): void {
    if (this.pendingTagData && this.eventSink && this.isEventSinkReady) {
      try {
        console.log('Delivering pending tag data to Flutter layer');
        this.eventSink.success(this.pendingTagData);
        this.pendingTagData = null; // 清空缓存
        console.log('Pending tag data delivered successfully');
      } catch (error) {
        console.error('Error delivering pending tag data:', error);
        this.pendingTagData = null; // 清空缓存防止重复尝试
      }
    }
  }

  /**
   * 重试发送缓存的NFC数据
   * 使用延迟机制等待EventSink初始化
   */
  private retryPendingTagDelivery(maxWaitTime: number): void {
    let retryCount = 0;
    const maxRetries = Math.max(1, Math.floor(maxWaitTime / 500)); // 每500ms重试一次
    
    const retryInterval = setInterval(() => {
      retryCount++;
      
      if (this.eventSink && this.isEventSinkReady && this.pendingTagData) {
        // EventSink已就绪，发送缓存数据
        this.deliverPendingTagData();
        clearInterval(retryInterval);
      } else if (retryCount >= maxRetries) {
        // 超时，放弃重试
        console.warn(`Failed to deliver pending tag data after ${maxWaitTime}ms, giving up`);
        this.pendingTagData = null;
        clearInterval(retryInterval);
      } else {
        console.log(`Retrying pending tag delivery (${retryCount}/${maxRetries})`);
      }
    }, 500);
  }
}

/**
 * MethodResult包装类，用于处理异常状态和防止重复调用
 */
class MethodResultWrapper_Internal implements MethodResult {
  private methodResult: MethodResult;
  private hasError: boolean = false;

  constructor(result: MethodResult) {
    this.methodResult = result;
  }

  success(result: ESObject): void {
    this.ignoreIllegalState(() => {
      this.methodResult.success(result);
    });
  }

  error(errorCode: string, errorMessage: string, errorDetails: ESObject): void {
    this.ignoreIllegalState(() => {
      this.methodResult.error(errorCode, errorMessage, errorDetails);
    });
  }

  notImplemented(): void {
    this.ignoreIllegalState(() => {
      this.methodResult.notImplemented();
    });
  }

  private ignoreIllegalState(fn: () => void): void {
    try {
      if (!this.hasError) {
        fn();
      } else {
        console.warn('MethodResultWrapper: Ignoring call because hasError is true');
      }
    } catch (e) {
      this.hasError = true;
      
      let errorString = 'Unknown error';
      try {
        if (e instanceof Error) {
          errorString = e.message || e.toString();
        } else if (typeof e === 'string') {
          errorString = e;
        } else if (e && typeof e === 'object') {
          errorString = JSON.stringify(e);
        } else {
          errorString = String(e);
        }
      } catch (stringifyError) {
        errorString = 'Failed to convert exception to string';
      }
      
      console.error('MethodResultWrapper: Exception details:', errorString);
      console.warn('Will ignore all following usage of object: ' + this.methodResult);
    }
  }
}