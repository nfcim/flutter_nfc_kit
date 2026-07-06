import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:ndef/utilities.dart';

/// MIFARE Classic 鸿蒙端读写功能测试页
///
/// 用于测试 ohos 实现的以下功能：
/// 1. poll()                - 轮询标签
/// 2. authenticateSector()  - 扇区认证（Key A / Key B）
/// 3. readBlock()           - 读取单块
/// 4. writeBlock()          - 写入单块
/// 5. readSector()          - 读取整个扇区
/// 6. finish()              - 结束会话
class MifareTestPage extends StatefulWidget {
  const MifareTestPage({super.key});

  @override
  State<MifareTestPage> createState() => _MifareTestPageState();
}

class _MifareTestPageState extends State<MifareTestPage> {
  // ── 状态 ──
  NFCTag? _tag;
  bool _isBusy = false;

  // ── 输入参数 ──
  final _sectorController = TextEditingController(text: '1');
  final _blockController = TextEditingController(text: '4');
  final _keyAController = TextEditingController(text: 'FFFFFFFFFFFF');
  final _keyBController = TextEditingController(text: 'FFFFFFFFFFFF');
  final _writeDataController =
      TextEditingController(text: '48656C6C6F204E4643204B6974212121');

  // ── 日志 ──
  final List<String> _logs = [];

  @override
  void dispose() {
    _sectorController.dispose();
    _blockController.dispose();
    _keyAController.dispose();
    _keyBController.dispose();
    _writeDataController.dispose();
    super.dispose();
  }

  // ── 工具方法 ──

  void _log(String msg) {
    final time = DateTime.now().toIso8601String().substring(11, 19);
    setState(() {
      _logs.insert(0, '[$time] $msg');
      if (_logs.length > 50) _logs.removeLast();
    });
  }

  void _clearLog() => setState(() => _logs.clear());

  Future<void> _run(String name, Future<void> Function() action) async {
    setState(() => _isBusy = true);
    _log('▶ $name 开始');
    try {
      await action();
    } catch (e) {
      _log('✗ $name 失败: $e');
    } finally {
      setState(() => _isBusy = false);
    }
  }

  Uint8List _hexToBytes(String hex) {
    final clean = hex.replaceAll(RegExp(r'[\s,]'), '');
    return clean.toBytes();
  }

  String _bytesToHex(Uint8List bytes) => bytes.toHexString();

  /// 格式化字节数据为 hex + ASCII 双行显示
  String _formatHexWithAscii(Uint8List bytes) {
    final hex = bytes.toHexString();
    final ascii = String.fromCharCodes(bytes)
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '.');
    return '$hex | $ascii';
  }

  int get _sector => int.tryParse(_sectorController.text) ?? 0;
  int get _block => int.tryParse(_blockController.text) ?? 0;

  // ── 功能测试 ──

  /// 测试 1: 轮询标签
  Future<void> _testPoll() async {
    await _run('轮询标签', () async {
      final tag = await FlutterNfcKit.poll(
        timeout: const Duration(seconds: 20),
        readIso14443B: false,
        readIso15693: false,
      );
      setState(() => _tag = tag);
      _log('✓ 标签类型: ${tag.type}');
      _log('  ID: ${tag.id}');
      _log('  Standard: ${tag.standard}');
      _log('  ATQA: ${tag.atqa}, SAK: ${tag.sak}');
      if (tag.mifareInfo != null) {
        final m = tag.mifareInfo!;
        _log('  Mifare: ${m.type}, ${m.size}B, '
            '${m.blockCount}块, ${m.sectorCount}扇区');
      }
      _log('  NDEF: available=${tag.ndefAvailable}, '
          'writable=${tag.ndefWritable}');
    });
  }

  /// 测试 2: 扇区认证（Key A）
  Future<void> _testAuthKeyA() async {
    await _run('认证扇区 $_sector (Key A)', () async {
      final ok = await FlutterNfcKit.authenticateSector(
        _sector,
        keyA: _keyAController.text,
      );
      _log(ok ? '✓ Key A 认证成功' : '✗ Key A 认证失败');
    });
  }

  /// 测试 3: 扇区认证（Key B）
  Future<void> _testAuthKeyB() async {
    await _run('认证扇区 $_sector (Key B)', () async {
      final ok = await FlutterNfcKit.authenticateSector(
        _sector,
        keyB: _keyBController.text,
      );
      _log(ok ? '✓ Key B 认证成功' : '✗ Key B 认证失败');
    });
  }

  /// 测试 4: 读取单块
  Future<void> _testReadBlock() async {
    await _run('读取块 $_block', () async {
      final data = await FlutterNfcKit.readBlock(_block);
      _log('✓ 块 $_block: ${_formatHexWithAscii(data)}');
    });
  }

  /// 测试 5: 写入单块
  Future<void> _testWriteBlock() async {
    await _run('写入块 $_block', () async {
      final data = _writeDataController.text.replaceAll(RegExp(r'[\s,]'), '');
      if (data.length != 32) {
        _log('✗ 数据必须为 16 字节 (32 hex 字符)，当前 ${data.length ~/ 2} 字节');
        return;
      }
      await FlutterNfcKit.writeBlock(_block, data);
      _log('✓ 写入成功: $data');
    });
  }

  /// 测试 6: 读取整个扇区
  Future<void> _testReadSector() async {
    await _run('读取扇区 $_sector', () async {
      final data = await FlutterNfcKit.readSector(_sector);
      _log('✓ 扇区 $_sector (${data.length} 字节):');
      // 按块分组显示（每块 16 字节）
      for (int i = 0; i < data.length; i += 16) {
        final end = (i + 16 > data.length) ? data.length : i + 16;
        final blockData = data.sublist(i, end);
        final relativeBlock = i ~/ 16;
        _log('  块 sector-$_sector-$relativeBlock: ${_formatHexWithAscii(Uint8List.fromList(blockData))}');
      }
    });
  }

  /// 测试 7: 一键测试（认证 → 读 → 写 → 读回 → 读扇区）
  Future<void> _testAll() async {
    await _run('全流程测试', () async {
      // 认证
      final ok = await FlutterNfcKit.authenticateSector(
        _sector,
        keyA: _keyAController.text,
      );
      _log(ok ? '✓ 认证成功' : '✗ 认证失败，终止');
      if (!ok) return;

      // 读取原始数据
      final original = await FlutterNfcKit.readBlock(_block);
      _log('✓ 原始数据: ${_formatHexWithAscii(original)}');

      // 写入新数据
      final writeData = _writeDataController.text.replaceAll(RegExp(r'[\s,]'), '');
      await FlutterNfcKit.writeBlock(_block, writeData);
      _log('✓ 写入: $writeData');

      // 读回验证
      final readback = await FlutterNfcKit.readBlock(_block);
      _log('✓ 读回: ${_formatHexWithAscii(readback)}');

      final match = _bytesToHex(readback).toLowerCase() ==
          writeData.toLowerCase();
      _log(match ? '✅ 读写验证成功' : '❌ 读写数据不一致');

      // 读取整个扇区
      final sector = await FlutterNfcKit.readSector(_sector);
      _log('✓ 扇区数据 (${sector.length} 字节)');
    });
  }

  /// 测试 8: 结束会话
  Future<void> _testFinish() async {
    await _run('结束会话', () async {
      await FlutterNfcKit.finish();
      setState(() => _tag = null);
      _log('✓ 会话已结束');
    });
  }

  // ── UI ──

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MIFARE Classic 鸿蒙测试'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _clearLog,
            tooltip: '清空日志',
          ),
        ],
      ),
      body: Column(
        children: [
          // ── 标签信息卡片 ──
          if (_tag != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('标签: ${_tag!.type}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('ID: ${_tag!.id}'),
                  Text('Standard: ${_tag!.standard}'),
                  if (_tag!.mifareInfo != null)
                    Text('容量: ${_tag!.mifareInfo!.size}B, '
                        '${_tag!.mifareInfo!.sectorCount}扇区, '
                        '${_tag!.mifareInfo!.blockCount}块'),
                ],
              ),
            ),

          // ── 参数输入区 ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildInputField('扇区号', _sectorController),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildInputField('块号', _blockController),
                    ),
                  ],
                ),
                _buildInputField('Key A (hex)', _keyAController),
                _buildInputField('Key B (hex)', _keyBController),
                _buildInputField(
                    '写入数据 (32 hex)', _writeDataController),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // ── 按钮区 ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _buildButton('① 轮询标签', _testPoll, Colors.blue),
                _buildButton('② 认证KeyA', _testAuthKeyA, Colors.orange),
                _buildButton('② 认证KeyB', _testAuthKeyB, Colors.deepOrange),
                _buildButton('③ 读块', _testReadBlock, Colors.green),
                _buildButton('④ 写块', _testWriteBlock, Colors.red),
                _buildButton('⑤ 读扇区', _testReadSector, Colors.teal),
                _buildButton('★ 全流程', _testAll, Colors.purple),
                _buildButton('⑦ 结束会话', _testFinish, Colors.grey),
              ],
            ),
          ),

          const Divider(height: 1),

          // ── 日志区 ──
          Expanded(
            child: Container(
              color: Colors.black87,
              child: ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: _logs.length,
                itemBuilder: (context, index) {
                  final log = _logs[index];
                  final color = log.contains('✗') || log.contains('❌')
                      ? Colors.redAccent
                      : log.contains('✓') || log.contains('✅')
                          ? Colors.greenAccent
                          : log.contains('▶')
                              ? Colors.lightBlueAccent
                              : Colors.white70;
                  return Text(
                    log,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: color,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
        style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
      ),
    );
  }

  Widget _buildButton(
      String label, VoidCallback onPressed, Color color) {
    return ElevatedButton(
      onPressed: _isBusy ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        textStyle: const TextStyle(fontSize: 13),
      ),
      child: Text(label),
    );
  }
}
