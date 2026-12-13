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
      # ref: 3.6.0-ohos-1.0.1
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
| 3.22                      | 3.6.0-ohos-1.0.1 | master  |
| 3.27                      | 3.6.0-ohos-1.0.1 | master  |
| 3.35                      | 3.6.0-ohos-1.0.1 | master  |

<!-- tabs:end -->


### 1.2 OHOS setup

#### 1.2.1 Declare NFC permission

Add the NFC tag permission in `module.json5`:

```json
{
  "module": {
    "requestPermissions": [
      {
        "name": "ohos.permission.NFC_TAG"
      }
    ]
  }
}
```

`ohos.permission.NFC_TAG` is a normal-level permission granted by the system at install time (system_grant), so no runtime permission request is needed. Note that `ohos.permission.NFC` is the card emulation permission and does not grant tag read/write access.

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

Minimal example: check availability, poll a tag, read its NDEF records and finish the session.

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';

Future<void> readNdefTag() async {
  // 1. Check whether the NFC reader is available
  if (await FlutterNfcKit.nfcAvailability != NFCAvailability.available) {
    debugPrint('NFC is not available');
    return;
  }

  try {
    // 2. Poll a tag; a session starts once a tag is found,
    //    and an error with code 408 is thrown when no tag shows up in time
    final NFCTag tag = await FlutterNfcKit.poll(
      timeout: const Duration(seconds: 10),
    );
    debugPrint('Tag id: ${tag.id}, type: ${tag.type}');

    // 3. Read NDEF records if the tag supports NDEF
    if (tag.ndefAvailable == true) {
      final records = await FlutterNfcKit.readNDEFRecords();
      debugPrint('NDEF records: ${records.length}');
    }
  } on PlatformException catch (e) {
    // Errors carry HTTP-like codes, e.g. 405 when the tag has no NDEF support
    debugPrint('NFC error ${e.code}: ${e.message}');
  } finally {
    // 4. Always finish the session before the next poll
    await FlutterNfcKit.finish();
  }
}
```

Read and write a MIFARE Classic tag (OHOS and android only). Run it inside a session started by `poll()` with a MIFARE Classic tag polled:

```dart
Future<void> readWriteMifareClassic() async {
  try {
    // 1. Authenticate sector 1 with key A (6 bytes, as a hex string or Uint8List)
    final bool ok = await FlutterNfcKit.authenticateSector(
      1,
      keyA: 'FFFFFFFFFFFF',
    );
    if (!ok) {
      debugPrint('Authentication failed');
      return;
    }

    // 2. Read one 16-byte block (block 4 is the first data block of sector 1)
    final block = await FlutterNfcKit.readBlock(4);
    debugPrint('Block 4: ${block.length} bytes');

    // 3. Read the whole sector (4 blocks x 16 bytes for sector 1)
    final sector = await FlutterNfcKit.readSector(1);
    debugPrint('Sector 1: ${sector.length} bytes');

    // 4. Write one block with a hex string (Uint8List is also accepted);
    //    this overwrites the data stored in the block
    await FlutterNfcKit.writeBlock<String>(
      4,
      '0102030405060708090A0B0C0D0E0F10',
    );
  } on PlatformException catch (e) {
    debugPrint('NFC error ${e.code}: ${e.message}');
  } finally {
    await FlutterNfcKit.finish();
  }
}
```

For a complete application see [example](example/lib/main.dart), which includes a MIFARE Classic read/write test page demonstrating the full flow of `poll()`, `authenticateSector()`, `readBlock()`, `writeBlock()`, `readSector()`, and `finish()`.

## 2. Constraints

This document is verified based on the following versions:

1. Flutter: 3.22.0-ohos; SDK: 5.0.0(12); IDE: DevEco Studio: 5.1.0.828; ROM: 5.1.0.130 SP8;
2. Flutter: oh-3.27.4-dev; SDK: 5.0.0(12); IDE: DevEco Studio: 5.1.0.828; ROM: 5.1.0.130 SP8;
3. Flutter: 3.35.7-ohos-0.0.1; SDK: 6.0.1(21); IDE: DevEco Studio: 6.0.1.260; ROM: 6.0.0.120 SP6;

## 3. API

> **OHOS support note**: All APIs below are supported on OHOS (except `setIosAlertMessage`, which is for compatibility only). MIFARE Classic / Ultralight read/write APIs have been fixed for data errors (tag technology objects are cached to prevent native handle invalidation).

> [!TIP]
> For the "android Support", "iOS Support" and "ohos Support" columns: "yes" means supported; "no" means not supported; "partially" means partially supported.
>
> `readBlock` / `writeBlock`: android supports MIFARE Classic / Ultralight tags only; iOS supports ISO 15693 tags only.
>
> On android, `tagStream` needs the host Activity to forward discovered tags through `FlutterNfcKitPlugin.handleTag` (see the [example MainActivity](example/android/app/src/main/kotlin/im/nfc/flutter_nfc_kit/example/MainActivity.kt)). On iOS, `transceive` with ISO 15693 tags requires iOS 14 or later.

| Name | Description | Type | Input | Output | android Support | iOS Support | ohos Support |
|---|---|---|---|---|---|---|---|
| nfcAvailability | Check if NFC is available | Getter | void | Future<NFCAvailability> | yes | yes | yes |
| tagStream | NFC tag event stream | Stream | void | Stream<NFCTag> | yes | no | yes |
| poll | Poll/Scan NFC tags | function | optional options | Future<NFCTag> | yes | yes | yes |
| finish | Finish NFC operation and clean up resources | function | void | Future<void> | yes | yes | yes |
| transceive | Execute NFC transparent data transmission | function | String/Uint8List | Future<String> | yes | yes | yes |
| readNDEFRecords | Read NDEF data from NFC tag | function | void | Future<List<NDEFRecord>> | yes | yes | yes |
| writeNDEFRecords | Write NDEF data to NFC tag | function | List<NDEFRecord> | Future<void> | yes | yes | yes |
| makeNdefReadOnly | Set NFC tag to read-only mode | function | void | Future<void> | yes | yes | yes |
| authenticateSector | Authenticate sector of MIFARE Classic tag | function | int, optional keys | Future<bool> | yes | no | yes |
| readBlock | Read specified block of MIFARE tag | function | int | Future<Uint8List> | partially | partially | yes |
| readSector | Read entire sector of MIFARE Classic tag | function | int | Future<Uint8List> | yes | no | yes |
| writeBlock | Write to specified block of MIFARE tag | function | int, data | Future<void> | partially | partially | yes |
| setIosAlertMessage | Set iOS alert message (compatibility only) | function | String | Future<void> | no | yes | no |

## 4. License

Distributed under [The MIT License](LICENSE). Enjoy and contribute!
