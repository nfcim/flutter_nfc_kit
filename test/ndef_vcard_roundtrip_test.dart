import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ndef/ndef.dart' as ndef;
import 'package:ndef/utilities.dart';

void main() {
  test('text/vcard keeps unsupported properties through fromRaw and toRaw', () {
    const vcard =
        'BEGIN:VCARD\r\nVERSION:3.0\r\nFN:Jane Doe\r\nPHOTO;VALUE=uri:http://example.com/p.jpg\r\nEND:VCARD';
    final raw = NDEFRawRecord(
      '',
      Uint8List.fromList(utf8.encode(vcard)).toHexString(),
      Uint8List.fromList('text/vcard'.codeUnits).toHexString(),
      ndef.TypeNameFormat.media,
    );

    final decoded = NDEFRecordConvert.fromRaw(raw);
    final rewritten = decoded.toRaw();

    expect(decoded, isA<ndef.MimeRecord>());
    expect(utf8.decode(rewritten.payload.toBytes()), vcard);
  });
}
