# Flutter NFC Kit

[![pub version](https://img.shields.io/pub/v/flutter_nfc_kit)](https://pub.dev/packages/flutter_nfc_kit)
[![Test](https://github.com/nfcim/flutter_nfc_kit/actions/workflows/test.yml/badge.svg)](https://github.com/nfcim/flutter_nfc_kit/actions/workflows/test.yml)
[![Build Example App](https://github.com/nfcim/flutter_nfc_kit/actions/workflows/example-app.yml/badge.svg)](https://github.com/nfcim/flutter_nfc_kit/actions/workflows/example-app.yml)

Yet another plugin to provide NFC functionality on Android, iOS and browsers (by WebUSB, see below).

This plugin's functionalities include:

* read metadata and read & write NDEF records of tags / cards complying with:
  * ISO 14443 Type A & Type B (NFC-A / NFC-B / MIFARE Classic / MIFARE Plus / MIFARE Ultralight / MIFARE DESFire)
  * ISO 18092 (NFC-F / FeliCa)
  * ISO 15693 (NFC-V)
* R/W block / page / sector level data of tags complying with:
  * MIFARE Classic / Ultralight (Android only, MIFARE Classic Read & Write block for iOS)
  * ISO 15693 (iOS only)
* transceive raw commands with tags / cards complying with:
  * ISO 7816 Smart Cards (layer 4, in APDUs)
  * other device-supported technologies (layer 3, in raw commands, see documentation for platform-specific supportability)

Note that due to API limitations, not all operations are supported on all platforms.
**You are welcome to submit PRs to add support for any standard-specific operations.**

This library uses [ndef](https://pub.dev/packages/ndef) for NDEF record encoding & decoding.

## Contributing

Please refer to [CONTRIBUTING.md](https://github.com/nfcim/flutter_nfc_kit/blob/master/CONTRIBUTING.md) for more information.

## Setup

### Android

The Android plugin requires Java 17 or newer and Android 7.0 (API level 24)
or newer. The plugin and example app use Gradle 9.9.4, Android Gradle Plugin
9.5.3 and Kotlin 2.5.0.

AGP 9 release builds using optimized resource shrinking must keep non-final resource IDs enabled with `android.nonFinalResIds=true`.

To use this plugin on Android, you also need to:

* Add [android.permission.NFC](https://developer.android.com/reference/android/Manifest.permission.html#NFC) to your `AndroidManifest.xml`.

### iOS

This plugin now supports Swift package manager, and requires iOS 13+.

* Add [Near Field Communication Tag Reader Session Formats Entitlements](https://developer.apple.com/documentation/bundleresources/entitlements/com_apple_developer_nfc_readersession_formats) to your entitlements.
* Add [NFCReaderUsageDescription](https://developer.apple.com/documentation/bundleresources/information_property_list/nfcreaderusagedescription) to your `Info.plist`.
* Add [com.apple.developer.nfc.readersession.felica.systemcodes](https://developer.apple.com/documentation/bundleresources/information_property_list/systemcodes) and [com.apple.developer.nfc.readersession.iso7816.select-identifiers](https://developer.apple.com/documentation/bundleresources/information_property_list/select-identifiers) to your `Info.plist` as needed. WARNING: for iOS 14.5 and earlier versions, you **MUST** add them before invoking `poll` with `readIso18092` or `readIso15693` enabled, or your NFC **WILL BE TOTALLY UNAVAILABLE BEFORE REBOOT** due to a [CoreNFC bug](https://github.com/nfcim/flutter_nfc_kit/issues/23).
* Open Runner.xcworkspace with Xcode and navigate to project settings then the tab _Signing & Capabilities._
* Select the Runner in targets in left sidebar then press the "+ Capability" in the left upper corner and choose _Near Field Communication Tag Reading._

### Web

The web version of this plugin **does not actually support NFC** in browsers, but uses a specific [WebUSB protocol](https://github.com/nfcim/flutter_nfc_kit/blob/master/WebUSB.md), so that Flutter programs can communicate with dual-interface (NFC / USB) devices in a platform-independent way.

Make sure you understand the statement above and the protocol before using this plugin.

## Usage

We provide a [simple code example](https://github.com/nfcim/flutter_nfc_kit/blob/master/example/example.md) and an [example application](https://github.com/nfcim/flutter_nfc_kit/tree/master/example/lib).

Refer to the [documentation](https://pub.dev/documentation/flutter_nfc_kit/) for more information.

### Error codes

We use error codes with similar meaning as HTTP status code. Brief explanation and error cause in string (if available) will also be returned when an error occurs.

### Operation Mode

We provide two operation modes: polling (default) and event streaming. Both can give the same `NFCTag` object. Please see the [example](https://github.com/nfcim/flutter_nfc_kit/blob/master/example/example.md) for more details.

### Skipping automatic NDEF discovery (Android and iOS)

Applications that communicate with a card through raw commands can skip the
initial NDEF check on both platforms:

```dart
final tag = await FlutterNfcKit.poll(
  checkNDEF: false,
);
```

`checkNDEF` defaults to `true` and is ignored on Web. On Android, setting it to
`false` sets `FLAG_READER_SKIP_NDEF_CHECK`, so the platform's NDEF methods are
unavailable for that session. On iOS,
`checkNDEF: false` skips `queryNDEFStatus` after connecting: NDEF metadata stays
at its default values (`false`, zero or empty), even for an NDEF-capable tag.
The iOS NDEF methods still contact the tag when explicitly invoked. Raw
`transceive` commands remain available on both platforms. FeliCa PMm metadata
is still collected on iOS.

This avoids an extra exchange before the first application command. The time
saved depends on the device and tag; it does not change the polling technology
selection or guarantee a higher discovery success rate.

The existing `androidCheckNDEF` parameter is deprecated. If explicitly provided,
it overrides `checkNDEF` on Android only, preserving existing Android-only
behavior. Replace it with `checkNDEF` to control discovery on both platforms.

### Selected-mode ISO 15693 commands (iOS)

Call `iso15693Select()` after polling an ISO15693 tag and before sending
commands that require the Selected state:

```dart
final tag = await FlutterNfcKit.poll(readIso15693: true);
if (tag.type == NFCTagType.iso15693) {
  await FlutterNfcKit.iso15693Select();
  final response = await FlutterNfcKit.transceive(selectedModeCommand);
}
```

Pass the command to `transceive()` as a hex string or `Uint8List`, including
the request flags, command code and payload required by the tag. The tag remains
selected until it leaves the RF field or is reset to Ready, so
`iso15693Select()` only needs to be called once per session.

### Performance Optimization (Android)

For Android applications, you can optimize NFC tag detection performance using the `androidReaderModeFlags` parameter:

```dart
// Skip automatic NDEF discovery for ~500ms faster detection
// and disable platform sounds for custom feedback
const flags = 0x80 | 0x100; // FLAG_READER_SKIP_NDEF_CHECK | FLAG_READER_NO_PLATFORM_SOUNDS

final tag = await FlutterNfcKit.poll(
  androidReaderModeFlags: flags,
);
```

Common flags from [`NfcAdapter`](https://developer.android.com/reference/android/nfc/NfcAdapter#enableReaderMode(android.app.Activity,%20android.nfc.NfcAdapter.ReaderCallback,%20int,%20android.os.Bundle)):
- `0x80` - `FLAG_READER_SKIP_NDEF_CHECK`: Skip automatic NDEF discovery, improving detection speed by ~500ms
- `0x100` - `FLAG_READER_NO_PLATFORM_SOUNDS`: Disable system beep/vibration for custom audio/haptic feedback

These flags are particularly useful for applications that:
- Need fast tag detection (e.g., access control, fast payments)
- Implement custom user feedback instead of system sounds
- Use custom NDEF reading logic instead of automatic discovery
