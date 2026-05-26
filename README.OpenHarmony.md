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
      url: https://gitcode.com/OpenHarmony-Flutter/fluttertpc_flutter_nfc_kit.git
      # ref: 3.6.0-ohos.1.0.0-beta.1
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
| 3.22                      | 3.6.0-ohos.1.0.0-beta.1 | master  |
| 3.27                      | 3.6.0-ohos.1.0.0-beta.1 | master  |
| 3.35                      | 3.6.0-ohos.1.0.0-beta.1 | master  |

<!-- tabs:end -->


### 1.2 OHOS setup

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

### 1.3 Usage

For use cases [example](example/lib/main.dart).

## 2. Constraints

This document is verified based on the following versions:

1. Flutter: 3.22.0-ohos; SDK: 5.0.0(12); IDE: DevEco Studio: 5.1.0.828; ROM: 5.1.0.130 SP8;
2. Flutter: oh-3.27.4-dev; SDK: 5.0.0(12); IDE: DevEco Studio: 5.1.0.828; ROM: 5.1.0.130 SP8;
3. Flutter: 3.35.7-ohos-0.0.1; SDK: 6.0.1(21); IDE: DevEco Studio: 6.0.1.260; ROM: 6.0.0.120 SP6;

## 3. API

> "ohos Support" "yes" means supported; "no" means not supported; "partially" means partially supported.

| Name | Description | Type | Input | Output | ohos Support |
|---|---|---|---|---|---|
| nfcAvailability | Check if NFC is available | Getter | void | Future<NFCAvailability> | yes |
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
