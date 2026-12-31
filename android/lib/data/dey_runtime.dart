import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel, rootBundle;
import 'package:zstandard/zstandard.dart';

import 'dey_installer.dart';
import 'ganjoor_pack.dart';
import 'store.dart';

class DeyRuntime {
  static const _channel = MethodChannel('souren/dey');

  static Future<Map<String, dynamic>?> run(String task) async {
    if (!await DeyInstaller.isInstalled()) return null;
    if (!await GanjoorPack.isInstalled()) {
      throw StateError('پک گنجور سورن نصب نیست؛ ابتدا دادهٔ گنجور را دانلود کن.');
    }
    final dir = await SharedFiles.dir();
    final compressedIndex = await SharedFiles.file('souren-ganjoor-index.json.zst');
    final pack = await SharedFiles.file('souren-ganjoor-pack.bin');
    final indexFile = File('$dir/dey-ganjoor-index.json');
    if (!await indexFile.exists()) {
      final raw = await Zstandard().decompress(await compressedIndex.readAsBytes());
      if (raw == null) throw const FormatException('بازکردن شاخص گنجور ناموفق بود.');
      await indexFile.writeAsBytes(raw, flush: true);
    }
    final datasetFile = await SharedFiles.file('dey-word-dataset.json');
    if (!await datasetFile.exists()) {
      final raw = await rootBundle.loadString('assets/db/dataset.json');
      await datasetFile.writeAsString(raw, flush: true);
    }
    final modelRoot = '$dir/dey-brain/1.0.0/dey_brain_pack';
    final wordDb = '$dir/dey-words.sqlite';
    final cache = '$dir/dey-search-index.sqlite';
    final encoded = await _channel.invokeMethod<String>('run', {
      'task': task,
      'modelRoot': modelRoot,
      'ganjoorIndex': indexFile.path,
      'ganjoorPack': pack.path,
      'dataset': datasetFile.path,
      'wordDb': wordDb,
      'cache': cache,
    });
    if (encoded == null) return null;
    return jsonDecode(encoded) as Map<String, dynamic>;
  }

  static Future<String?> fallbackLookup(String task) async {
    final d = await Dictionary.load();
    final cleaned = task
        .replaceAll(RegExp(r'^(معنی|معنای|مفهوم)\s+'), '')
        .replaceAll(RegExp(r'\s+(چیست|چیه|یعنی چیست)\??$'), '')
        .replaceAll(RegExp(r'[؟?]'), '')
        .trim();
    if (cleaned.isEmpty) return null;
    final exact = d.entries.where((e) =>
        e.ar == cleaned || e.fa.any((meaning) => meaning == cleaned));
    final hit = exact.isNotEmpty ? exact.first : null;
    if (hit == null || hit.fa.isEmpty) return null;
    return '«${hit.ar}» یعنی ${hit.fa.join('؛ ')}';
  }
}

