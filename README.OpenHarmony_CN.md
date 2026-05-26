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
      url: https://gitcode.com/OpenHarmony-Flutter/fluttertpc_flutter_nfc_kit.git
      # 3.6.0-ohos.1.0.0-beta.1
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
| 3.22          | 3.6.0-ohos.1.0.0-beta.1 | master |
| 3.27          | 3.6.0-ohos.1.0.0-beta.1 | master |
| 3.35          | 3.6.0-ohos.1.0.0-beta.1 | master |

<!-- tabs:end -->

### 1.2 OHOS 配置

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

### 1.3 使用示例

使用案例详见 [example](example/lib/main.dart)

## 2. 约束与限制

在以下版本中已测试通过

1. Flutter: 3.22.0-ohos; SDK: 5.0.0(12); IDE: DevEco Studio: 5.1.0.828; ROM: 5.1.0.130 SP8;
2. Flutter: oh-3.27.4-dev; SDK: 5.0.0(12); IDE: DevEco Studio: 5.1.0.828; ROM: 5.1.0.130 SP8;
3. Flutter: 3.35.7-ohos-0.0.1; SDK: 6.0.1(21); IDE: DevEco Studio: 6.0.1.260; ROM: 6.0.0.120 SP6;

## 3. API

> "ohos Support" 列为 yes 表示 OHOS 支持；no 表示不支持；partially 表示部分支持。

| Name | Description | Type | Input | Output | ohos Support |
|---|---|---|---|---|---|
| nfcAvailability | 检查NFC功能是否可用 | Getter | void | Future<NFCAvailability> | yes |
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
