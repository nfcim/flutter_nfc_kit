<p align="center">
  <h1 align="center"> <code>flutter_nfc_kit</code> </h1>
</p>

本项目基于 [flutter_nfc_kit](https://pub.dev/packages/flutter_nfc_kit) 开发。

## 1. 安装与使用

### 1.1 安装方式

进入到工程目录并在 pubspec.yaml 中添加以下依赖：

<!-- tabs:start -->

#### pubspec.yaml

```yaml
...

dependencies:
  flutter_iot_wifi:
    git:
      url: https://gitcode.com/CPF-Flutter/fluttertpc_flutter_nfc_kit.git
      # 3.6.0-ohos-1.0.0
      ref: TAG  # 请根据下方TAG版本对应表选择TAG

...
```

执行命令

```bash
flutter pub get
```

### TAG 版本对应表

| Flutter 框架版本  | TAG                     | 分支     |
|---------------|-------------------------|--------|
| 3.22          | 3.6.0-ohos-1.0.0 | master |
| 3.27          | 3.6.0-ohos-1.0.0 | master |
| 3.35          | 3.6.0-ohos-1.0.0 | master |

<!-- tabs:end -->

### 1.2 OHOS 配置

#### 1.2.1 声明 NFC 权限

在 `module.json5` 中声明 NFC 权限：

```json
{
  "module": {
    "requestPermissions": [
      {
        "name": "ohos.permission.NFC",
        "reason": "$string:NFC_permission_reason",
        "usedScene": {
          "abilities": [
            "EntryAbility"
          ],
          "when": "inuse"
        }
      }
    ]
  }
}
```

#### 1.2.2 声明 NFC 标签 action 与技术类型

在 `module.json5` 的 `abilities` → `skills` 中配置 NFC 相关声明（参考 [NFC 标签读写开发指南](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/nfc-tag-access-guide)）：

```json5
{
  "module": {
    "abilities": [
      {
        "name": "EntryAbility",
        "skills": [
          {
            "actions": [
              "action.system.home",
              // 前台读写和后台读写都必须包含此 action
              "ohos.nfc.tag.action.TAG_FOUND"
            ],
            // uris 仅后台读写需要声明；前台读写通过 tag.on('readerMode') 动态注册，无需声明
            "uris": [
              {"type": "tag-tech/NfcA"},
              {"type": "tag-tech/NfcB"},
              {"type": "tag-tech/NfcF"},
              {"type": "tag-tech/NfcV"},
              {"type": "tag-tech/IsoDep"},
              {"type": "tag-tech/Ndef"},
              {"type": "tag-tech/MifareClassic"},
              {"type": "tag-tech/MifareUL"},
              {"type": "tag-tech/NdefFormatable"}
            ]
          }
        ]
      }
    ]
  }
}
```

**配置说明**：

- `actions` 中的 `ohos.nfc.tag.action.TAG_FOUND`：**前台读写和后台读写都必须声明**。
- `uris` 中的 `tag-tech/*` 技术类型：仅**后台读写**需要声明，系统据此匹配标签后通过 Intent 拉起应用。如仅需前台读写，可省略 `uris`。
- 根据实际需要选择标签技术类型，无需全部声明。

### 1.3 前台读写与后台读写

鸿蒙 NFC 标签读写支持两种互补的模式：

1. **前台读写**（readerMode）：用户先打开应用并进入刷卡页面后触碰标签。插件内部通过 `tag.on('readerMode')` 动态注册前台优先功能，NFC 标签通过回调直接接收，无系统弹窗，应用优先处理，并禁用卡模拟（纯读卡模式）。应用切到后台时自动取消注册。
2. **后台读写**（Intent）：应用不在前台时，系统根据 `module.json5` 中声明的 `tag-tech/*` 类型匹配标签后，通过 Intent 拉起应用，在 `EntryAbility` 的 `onCreate` / `onNewWant` 中通过 `tag.getTagInfo(want)` 获取标签信息。

> 两种模式都要求 `module.json5` 的 `actions` 中包含 `ohos.nfc.tag.action.TAG_FOUND`；`uris` 仅后台读写需要。

> 注意：当应用被后台 NFC 标签 Intent 拉起时，`onCreate` 先执行但 plugin 可能尚未初始化（为 null）。`EntryAbility` 会缓存 `Want` 和 `TagInfo`，待 `configureFlutterEngine` 中 plugin 初始化完成后再处理。详见 [example EntryAbility](example/ohos/entry/src/main/ets/entryability/EntryAbility.ets)。

### 1.4 使用示例

使用案例详见 [example](example/lib/main.dart)，其中包含 MIFARE Classic 读写功能测试页，演示了 `poll()`、`authenticateSector()`、`readBlock()`、`writeBlock()`、`readSector()`、`finish()` 的完整流程。

## 2. 约束与限制

在以下版本中已测试通过

1. Flutter: 3.22.0-ohos; SDK: 5.0.0(12); IDE: DevEco Studio: 5.1.0.828; ROM: 5.1.0.130 SP8;
2. Flutter: oh-3.27.4-dev; SDK: 5.0.0(12); IDE: DevEco Studio: 5.1.0.828; ROM: 5.1.0.130 SP8;
3. Flutter: 3.35.7-ohos-0.0.1; SDK: 6.0.1(21); IDE: DevEco Studio: 6.0.1.260; ROM: 6.0.0.120 SP6;

## 3. API

> **ohos 支持说明**：以下 API 在 OHOS 端均已适配（`setIosAlertMessage` 除外，仅用于兼容性）。MIFARE Classic / Ultralight 相关读写 API 已修复数据报错问题（通过缓存 tag technology 对象避免 native handle 失效）。

> "ohos Support" 列为 yes 表示 OHOS 支持；no 表示不支持；partially 表示部分支持。

| Name | Description | Type | Input | Output | ohos Support |
|---|---|---|---|---|---|
| nfcAvailability | 检查NFC功能是否可用 | Getter | void | Future<NFCAvailability> | yes |
| tagStream | NFC标签事件流 | Stream | void | Stream<NFCTag> | yes |
| poll | 轮询扫描NFC标签 | function | 可选配置 | Future<NFCTag> | yes |
| finish | 结束NFC操作并清理资源 | function | void | Future<void> | yes |
| transceive | 执行NFC数据透传操作 | function | String/Uint8List | Future<String> | yes |
| readNDEFRecords | 读取NFC标签上的NDEF数据 | function | void | Future<List<NDEFRecord>> | yes |
| writeNDEFRecords | 向NFC标签写入NDEF数据 | function | List<NDEFRecord> | Future<void> | yes |
| makeNdefReadOnly | 将NFC标签设置为只读模式 | function | void | Future<void> | yes |
| authenticateSector | 对MIFARE Classic标签的扇区进行认证 | function | int, 可选密钥 | Future<bool> | yes |
| readBlock | 读取MIFARE标签的指定块数据 | function | int | Future<Uint8List> | yes |
| readSector | 读取MIFARE Classic标签的整个扇区数据 | function | int | Future<Uint8List> | yes |
| writeBlock | 向MIFARE标签的指定块写入数据 | function | int, 数据 | Future<void> | yes |
| setIosAlertMessage | 设置iOS提示信息（仅用于兼容性，无实际功能） | function | String | Future<void> | no |

## 4. 开源协议

遵循 [The MIT License](LICENSE)。欢迎使用与贡献。
