import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel, rootBundle;
import 'package:zstandard/zstandard.dart';

import 'dey_installer.dart';
import 'store.dart';

class DeyRuntime {
  static const _channel = MethodChannel('souren/dey');

  static Future<Map<String, dynamic>> run(String task) async {
    if (!await DeyInstaller.isInstalled()) {
      throw StateError('مدل دِی نصب نیست؛ ابتدا آن را دانلود و نصب کن.');
    }

    final dir = await SharedFiles.dir();
    final compressedIndex =
        await SharedFiles.file('souren-ganjoor-index.json.zst');
    final pack = await SharedFiles.file('souren-ganjoor-pack.bin');

    // Distinguish genuinely absent downloads from corrupt or mismatched data.
    if (!await compressedIndex.exists() ||
        !await pack.exists() ||
        await compressedIndex.length() == 0 ||
        await pack.length() == 0) {
      throw StateError(
        'پک گنجور سورن هنوز دانلود نشده است؛ ابتدا دادهٔ گنجور را دانلود کن.',
      );
    }

    // Always expand the currently installed index. The previous implementation
    // only created this file once, leaving stale pre-v1/pre-v4 JSON in filesDir
    // after the app's compressed index had been updated.
    final raw = await Zstandard().decompress(
      await compressedIndex.readAsBytes(),
    );
    if (raw == null) {
      throw const FormatException('بازکردن شاخص فشردهٔ گنجور ناموفق بود.');
    }

    final decodedIndex = jsonDecode(utf8.decode(raw));
    if (decodedIndex is! Map) {
      throw const FormatException('ساختار شاخص گنجور معتبر نیست.');
    }
    final index = Map<String, dynamic>.from(decodedIndex);
    final format = (index['format'] as num?)?.toInt();
    final schemaVersion = (index['schema_version'] as num?)?.toInt();
    final packBytes = (index['pack_bytes'] as num?)?.toInt();
    if (format != 1 ||
        schemaVersion == null ||
        schemaVersion < 4 ||
        packBytes == null ||
        index['files'] is! Map ||
        (index['files'] as Map).isEmpty ||
        index['chunks'] is! List ||
        (index['chunks'] as List).isEmpty) {
      throw const FormatException(
        'شاخص گنجور پشتیبانی نمی‌شود؛ قالب مورد انتظار سورن format 1 و schema v4 است.',
      );
    }
    final actualPackBytes = await pack.length();
    if (packBytes != actualPackBytes) {
      throw FormatException(
        'اندازهٔ پک گنجور با شاخص آن یکسان نیست '
        '(index: $packBytes، pack: $actualPackBytes بایت).',
      );
    }

    final indexFile = File('$dir/dey-ganjoor-index.json');
    final temporary = File('${indexFile.path}.tmp');
    final backup = File('${indexFile.path}.previous');
    if (await temporary.exists()) await temporary.delete();
    if (await backup.exists()) await backup.delete();
    await temporary.writeAsBytes(raw, flush: true);

    final hadIndex = await indexFile.exists();
    if (hadIndex) await indexFile.rename(backup.path);
    try {
      await temporary.rename(indexFile.path);
    } catch (_) {
      if (hadIndex && await backup.exists()) {
        await backup.rename(indexFile.path);
      }
      rethrow;
    }
    if (await backup.exists()) await backup.delete();

    final datasetFile = await SharedFiles.file('dey-word-dataset.json');
    if (!await datasetFile.exists()) {
      final dataset = await rootBundle.loadString('assets/db/dataset.json');
      await datasetFile.writeAsString(dataset, flush: true);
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
    if (encoded == null) {
      throw StateError('موتور دِی پاسخی برنگرداند.');
    }
    final result = jsonDecode(encoded);
    if (result is! Map || result['answer'] is! String) {
      throw const FormatException('ساختار پاسخ موتور دِی معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }
}
