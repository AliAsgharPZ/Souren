import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel, rootBundle;
import 'package:zstandard/zstandard.dart';

import 'dey_installer.dart';
import 'ganjoor_pack.dart';
import 'store.dart';

class _GanjoorIndexState {
  const _GanjoorIndexState({
    required this.compatible,
    required this.detail,
    this.raw,
    this.index,
  });

  final bool compatible;
  final String detail;
  final List<int>? raw;
  final Map<String, dynamic>? index;
}

class DeyRuntime {
  static const _channel = MethodChannel('souren/dey');

  /// Reads and validates the installed Ganjoor index. Never throws for a
  /// missing/corrupt/old-format index: the caller decides whether to
  /// refresh it or to run Dey in explicit word-database-only mode.
  static Future<_GanjoorIndexState> _readIndex() async {
    final compressedIndex =
        await SharedFiles.file('souren-ganjoor-index.json.zst');
    final pack = await SharedFiles.file('souren-ganjoor-pack.bin');
    if (!await compressedIndex.exists() ||
        !await pack.exists() ||
        await compressedIndex.length() == 0 ||
        await pack.length() == 0) {
      return const _GanjoorIndexState(
        compatible: false,
        detail: 'پک گنجور سورن هنوز دانلود نشده است',
      );
    }
    final List<int>? raw;
    try {
      raw = await Zstandard().decompress(await compressedIndex.readAsBytes());
    } catch (e) {
      return _GanjoorIndexState(
        compatible: false,
        detail: 'بازکردن شاخص فشردهٔ گنجور ناموفق بود: $e',
      );
    }
    if (raw == null) {
      return const _GanjoorIndexState(
        compatible: false,
        detail: 'بازکردن شاخص فشردهٔ گنجور ناموفق بود',
      );
    }
    final Object? decodedIndex;
    try {
      decodedIndex = jsonDecode(utf8.decode(raw));
    } catch (e) {
      return _GanjoorIndexState(
        compatible: false,
        detail: 'ساختار شاخص گنجور معتبر نیست: $e',
        raw: raw,
      );
    }
    if (decodedIndex is! Map) {
      return _GanjoorIndexState(
        compatible: false,
        detail: 'ساختار شاخص گنجور معتبر نیست',
        raw: raw,
      );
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
      return _GanjoorIndexState(
        compatible: false,
        detail: 'شاخص گنجور پشتیبانی نمی‌شود؛ قالب موجود '
            'format ${format ?? 'نامشخص'} و schema '
            'v${schemaVersion ?? 'نامشخص'} است و قالب مورد انتظار سورن '
            'format 1 و schema v4 است',
        raw: raw,
        index: index,
      );
    }
    final actualPackBytes = await pack.length();
    if (packBytes != actualPackBytes) {
      return _GanjoorIndexState(
        compatible: false,
        detail: 'اندازهٔ پک گنجور با شاخص آن یکسان نیست '
            '(index: $packBytes، pack: $actualPackBytes بایت)',
        raw: raw,
        index: index,
      );
    }
    return _GanjoorIndexState(
      compatible: true,
      detail: 'format 1 schema v$schemaVersion',
      raw: raw,
      index: index,
    );
  }

  static Future<Map<String, dynamic>> run(String task) async {
    if (!await DeyInstaller.isInstalled()) {
      throw StateError('مدل دِی نصب نیست؛ ابتدا آن را دانلود و نصب کن.');
    }

    final dir = await SharedFiles.dir();
    final pack = await SharedFiles.file('souren-ganjoor-pack.bin');

    // An old/incompatible Ganjoor index (pre format 1 / schema v4, as
    // left on a phone by an older app version) must not kill the whole
    // Dey query. First try to refresh the pack automatically; only if
    // that also fails does Dey run in explicit word-database-only mode,
    // with the Ganjoor status stated in the answer (see dey_bridge.py).
    var state = await _readIndex();
    var ganjoorStatus = 'ok';
    var ganjoorDetail = state.detail;
    if (!state.compatible) {
      try {
        await GanjoorPack.download();
        state = await _readIndex();
        if (state.compatible) {
          ganjoorStatus = 'refreshed';
          ganjoorDetail = 'شاخص قدیمی/ناسازگار گنجور خودکار تازه‌سازی شد '
              '(${state.detail})';
        } else {
          ganjoorStatus = 'incompatible';
          ganjoorDetail = '${state.detail}؛ تازه‌سازی خودکار هم شاخص '
              'سازگار نیاورد';
        }
      } catch (e) {
        ganjoorStatus = 'incompatible';
        ganjoorDetail = '${state.detail}؛ تازه‌سازی خودکار ناموفق بود: $e';
      }
    }

    // Always expand the currently installed index. The previous implementation
    // only created this file once, leaving stale pre-v1/pre-v4 JSON in filesDir
    // after the app's compressed index had been updated. In incompatible
    // mode the old index is written as-is so the bridge can see and report
    // the real format/schema instead of guessing.
    final indexFile = File('$dir/dey-ganjoor-index.json');
    final raw = state.raw ??
        utf8.encode(jsonEncode({
          'format': 0,
          'schema_version': 0,
          'pack_bytes': 0,
          'files': <String, dynamic>{},
          'chunks': <dynamic>[],
        }));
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
      'ganjoorStatus': ganjoorStatus,
      'ganjoorDetail': ganjoorDetail,
    });
    if (encoded == null) {
      throw StateError('موتور دِی پاسخی برنگرداند.');
    }
    final result = jsonDecode(encoded);
    if (result is! Map || result['answer'] is! String) {
      throw const FormatException('ساختار پاسخ موتور دِی معتبر نیست.');
    }
    final answer = Map<String, dynamic>.from(result);
    answer['ganjoor_status'] = ganjoorStatus;
    answer['ganjoor_detail'] = ganjoorDetail;
    return answer;
  }
}
