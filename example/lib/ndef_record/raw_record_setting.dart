import 'package:flutter/material.dart';

import 'package:ndef/ndef.dart' as ndef;
import 'package:ndef/utilities.dart';

class NDEFRecordSetting extends StatefulWidget {
  final ndef.NDEFRecord record;
  NDEFRecordSetting({super.key, ndef.NDEFRecord? record})
      : record = record ?? ndef.NDEFRecord();
  @override
  State createState() => _NDEFRecordSetting();
}

class _NDEFRecordSetting extends State<NDEFRecordSetting> {
  final GlobalKey _formKey = GlobalKey<FormState>();
  late TextEditingController _identifierController;
  late TextEditingController _payloadController;
  late TextEditingController _typeController;
  late int _dropButtonValue;

  @override
  initState() {
    super.initState();

    if (widget.record.id == null) {
      _identifierController =
          TextEditingController.fromValue(TextEditingValue(text: ""));
    } else {
      _identifierController = TextEditingController.fromValue(
          TextEditingValue(text: widget.record.id!.toHexString()));
    }
    if (widget.record.payload == null) {
      _payloadController =
          TextEditingController.fromValue(TextEditingValue(text: ""));
    } else {
      _payloadController = TextEditingController.fromValue(
          TextEditingValue(text: widget.record.payload!.toHexString()));
    }
    if (widget.record.encodedType == null &&
        widget.record.decodedType == null) {
      // bug in ndef package (fixed in newest version)
      _typeController =
          TextEditingController.fromValue(TextEditingValue(text: ""));
    } else {
      _typeController = TextEditingController.fromValue(
          TextEditingValue(text: widget.record.type!.toHexString()));
    }
    // 修复：正确映射TNF值到下拉菜单索引
    _dropButtonValue = _getDropdownIndexFromTNF(widget.record.tnf);
  }

  int _getDropdownIndexFromTNF(ndef.TypeNameFormat tnf) {
    switch (tnf) {
      case ndef.TypeNameFormat.empty:
        return 0;
      case ndef.TypeNameFormat.nfcWellKnown:
        return 1;
      case ndef.TypeNameFormat.media:
        return 2;
      case ndef.TypeNameFormat.absoluteURI:
        return 3;
      case ndef.TypeNameFormat.nfcExternal:
        return 4;
      case ndef.TypeNameFormat.unchanged:
        return 5;
      case ndef.TypeNameFormat.unknown:
      default:
        return 6;
    }
  }

  ndef.TypeNameFormat _getTNFFromDropdownIndex(int index) {
    switch (index) {
      case 0:
        return ndef.TypeNameFormat.empty;
      case 1:
        return ndef.TypeNameFormat.nfcWellKnown;
      case 2:
        return ndef.TypeNameFormat.media;
      case 3:
        return ndef.TypeNameFormat.absoluteURI;
      case 4:
        return ndef.TypeNameFormat.nfcExternal;
      case 5:
        return ndef.TypeNameFormat.unchanged;
      case 6:
      default:
        return ndef.TypeNameFormat.unknown;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
        home: Scaffold(
            appBar: AppBar(
              title: Text('Set Record'),
            ),
            body: Center(
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Form(
                        key: _formKey,
                        autovalidateMode: AutovalidateMode.always,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: <Widget>[
                            DropdownButton(
                              value: _dropButtonValue,
                              items: [
                                DropdownMenuItem(
                                  child: Text('empty'),
                                  value: 0,
                                ),
                                DropdownMenuItem(
                                  child: Text('nfcWellKnown'),
                                  value: 1,
                                ),
                                DropdownMenuItem(
                                  child: Text('media'),
                                  value: 2,
                                ),
                                DropdownMenuItem(
                                  child: Text('absoluteURI'),
                                  value: 3,
                                ),
                                DropdownMenuItem(
                                    child: Text('nfcExternal'), value: 4),
                                DropdownMenuItem(
                                    child: Text('unchanged'), value: 5),
                                DropdownMenuItem(
                                  child: Text('unknown'),
                                  value: 6,
                                ),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _dropButtonValue = value as int;
                                });
                              },
                            ),
                            TextFormField(
                              decoration:
                                  InputDecoration(labelText: 'identifier'),
                              validator: (v) {
                                return v!.trim().length % 2 == 0
                                    ? null
                                    : 'length must be even';
                              },
                              controller: _identifierController,
                            ),
                            TextFormField(
                              decoration: InputDecoration(labelText: 'type'),
                              validator: (v) {
                                return v!.trim().length % 2 == 0
                                    ? null
                                    : 'length must be even';
                              },
                              controller: _typeController,
                            ),
                            TextFormField(
                              decoration: InputDecoration(labelText: 'payload'),
                              validator: (v) {
                                return v!.trim().length % 2 == 0
                                    ? null
                                    : 'length must be even';
                              },
                              controller: _payloadController,
                            ),
                            ElevatedButton(
                              child: Text('OK'),
                              onPressed: () {
                                if ((_formKey.currentState as FormState)
                                    .validate()) {
                                  Navigator.pop(
                                      context,
                                      ndef.NDEFRecord(
                                          tnf: _getTNFFromDropdownIndex(_dropButtonValue), // 使用新的映射方法
                                          type:
                                              (_typeController.text).toBytes(),
                                          id: (_identifierController.text)
                                              .toBytes(),
                                          payload: (_payloadController.text)
                                              .toBytes()));
                                }
                              },
                            ),
                            ElevatedButton(
                              child: Text('Delete'),
                              onPressed: () {
                                if ((_formKey.currentState as FormState)
                                    .validate()) {
                                  Navigator.pop(context, 'Delete');
                                }
                              },
                            ),
                          ],
                        ))))));
  }
}
