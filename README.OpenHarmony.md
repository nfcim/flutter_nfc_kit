<p align="center">
  <h1 align="center"> <code>flutter_nfc_kit</code> </h1>
</p>

This project is based on [flutter_nfc_kit](https://pub.dev/packages/flutter_nfc_kit).

## 1. Installation and Usage

### 1.1 Installation Method

Enter the project directory and add the following dependency to pubspec.yaml:

<!-- tabs:start -->

#### pubspec.yaml

```yaml
...

dependencies:
  flutter_nfc_kit:
    git:
      url: https://gitcode.com/CPF-Flutter/fluttertpc_flutter_nfc_kit.git
      # ref: 3.6.0-ohos.1.0.0
      ref: TAG   # Please select the TAG to the TAG Version Mapping
...
```

Execute the command

```bash
flutter pub get
```

### TAG Version Mapping

| Flutter Framework Version | TAG                     | Branch  |
|---------------------------|-------------------------|---------|
| 3.22                      | 3.6.0-ohos.1.0.0 | master  |
| 3.27                      | 3.6.0-ohos.1.0.0 | master  |
| 3.35                      | 3.6.0-ohos.1.0.0 | master  |

<!-- tabs:end -->


### 1.2 OHOS setup

#### 1.2.1 Declare NFC permission

Add the NFC permission in `module.json5`:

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

#### 1.2.2 Declare NFC tag action and technologies

Configure NFC-related declarations in `module.json5` → `abilities` → `skills` (see [NFC Tag Access Guide](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/nfc-tag-access-guide)):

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
              // Required for both foreground and background dispatch
              "ohos.nfc.tag.action.TAG_FOUND"
            ],
            // uris is only needed for background dispatch; foreground dispatch uses tag.on('readerMode') dynamic registration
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

**Configuration notes**:

- `actions` containing `ohos.nfc.tag.action.TAG_FOUND`: **Required for both foreground and background dispatch**.
- `uris` with `tag-tech/*` types: Only needed for **background dispatch** — the system matches tags against these types before launching the app via Intent. If only foreground dispatch is needed, `uris` can be omitted.
- Select tag technology types according to your needs; declaring all is not required.

### 1.3 Foreground dispatch and background dispatch

HarmonyOS NFC tag read/write supports two complementary modes:

1. **Foreground dispatch** (readerMode): The user opens the app and enters the card-reading page before tapping the tag. The plugin dynamically registers foreground priority via `tag.on('readerMode')` internally. NFC tags are received directly via the callback, no system dialog is shown, the app gets priority, and card emulation is disabled (reader-only mode). Registration is automatically unregistered when the app goes to background.
2. **Background dispatch** (Intent): When the app is not in the foreground, the system matches the tag against the `tag-tech/*` types declared in `module.json5`, then launches the app via Intent. Tag information is obtained via `tag.getTagInfo(want)` in `EntryAbility`'s `onCreate` / `onNewWant`.

> Both modes require `ohos.nfc.tag.action.TAG_FOUND` in `module.json5` `actions`; `uris` is only needed for background dispatch.

> Note: When the app is launched by a background NFC tag Intent, `onCreate` executes first but the plugin may not be initialized yet (null). `EntryAbility` caches the `Want` and `TagInfo`, and processes them after the plugin is initialized in `configureFlutterEngine`. See [example EntryAbility](example/ohos/entry/src/main/ets/entryability/EntryAbility.ets).

### 1.4 Usage

For use cases see [example](example/lib/main.dart), which includes a MIFARE Classic read/write test page demonstrating the full flow of `poll()`, `authenticateSector()`, `readBlock()`, `writeBlock()`, `readSector()`, and `finish()`.

## 2. Constraints

This document is verified based on the following versions:

1. Flutter: 3.22.0-ohos; SDK: 5.0.0(12); IDE: DevEco Studio: 5.1.0.828; ROM: 5.1.0.130 SP8;
2. Flutter: oh-3.27.4-dev; SDK: 5.0.0(12); IDE: DevEco Studio: 5.1.0.828; ROM: 5.1.0.130 SP8;
3. Flutter: 3.35.7-ohos-0.0.1; SDK: 6.0.1(21); IDE: DevEco Studio: 6.0.1.260; ROM: 6.0.0.120 SP6;

## 3. API

> **OHOS support note**: All APIs below are supported on OHOS (except `setIosAlertMessage`, which is for compatibility only). MIFARE Classic / Ultralight read/write APIs have been fixed for data errors (tag technology objects are cached to prevent native handle invalidation).

> "ohos Support" "yes" means supported; "no" means not supported; "partially" means partially supported.

| Name | Description | Type | Input | Output | ohos Support |
|---|---|---|---|---|---|
| nfcAvailability | Check if NFC is available | Getter | void | Future<NFCAvailability> | yes |
| tagStream | NFC tag event stream | Stream | void | Stream<NFCTag> | yes |
| poll | Poll/Scan NFC tags | function | optional options | Future<NFCTag> | yes |
| finish | Finish NFC operation and clean up resources | function | void | Future<void> | yes |
| transceive | Execute NFC transparent data transmission | function | String/Uint8List | Future<String> | yes |
| readNDEFRecords | Read NDEF data from NFC tag | function | void | Future<List<NDEFRecord>> | yes |
| writeNDEFRecords | Write NDEF data to NFC tag | function | List<NDEFRecord> | Future<void> | yes |
| makeNdefReadOnly | Set NFC tag to read-only mode | function | void | Future<void> | yes |
| authenticateSector | Authenticate sector of MIFARE Classic tag | function | int, optional keys | Future<bool> | yes |
| readBlock | Read specified block of MIFARE tag | function | int | Future<Uint8List> | yes |
| readSector | Read entire sector of MIFARE Classic tag | function | int | Future<Uint8List> | yes |
| writeBlock | Write to specified block of MIFARE tag | function | int, data | Future<void> | yes |
| setIosAlertMessage | Set iOS alert message (compatibility only) | function | String | Future<void> | no |

## 4. License

Distributed under [The MIT License](LICENSE). Enjoy and contribute!
