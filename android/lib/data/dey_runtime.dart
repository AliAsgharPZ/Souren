import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:zstandard/zstandard.dart';

import 'dey_installer.dart';
import 'ganjoor_pack.dart';
import 'store.dart';
import 'word_pack.dart';

class _GanjoorIndexState {
  const _GanjoorIndexState({
    required this.compatible,
    required this.detail,
    this.migrated = false,
    this.raw,
    this.index,
  });

  final bool compatible;
  final bool migrated;
  final String detail;
  final List<int>? raw;
  final Map<String, dynamic>? index;
}

class DeyRuntime {
  static const _channel = MethodChannel('souren/dey');

  /// Reads and validates the installed Ganjoor index. Never throws for a
  /// missing/corrupt/old-format index: the caller decides whether to
  /// refresh it; Dey never answers without the whole Ganjoor database.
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
    final filesOk = index['files'] is Map &&
        (index['files'] as Map).isNotEmpty;
    final chunksOk = index['chunks'] is List &&
        (index['chunks'] as List).isNotEmpty;
    if (format != 1 || schemaVersion == null || schemaVersion < 4) {
      // Migrate an old index in place from the same downloaded pack:
      // the seekable files/chunks structure is unchanged, only the
      // format/schema header predates format 1 / schema v4. Migration
      // is only accepted when the chunk table exactly covers the pack
      // file already on the phone, so Dey keeps access to the whole
      // downloaded Ganjoor database with no re-download and no
      // degraded answer.
      if (filesOk && chunksOk) {
        var chunkEnd = 0;
        var chunksValid = true;
        for (final chunk in index['chunks'] as List) {
          if (chunk is! Map ||
              chunk['compressed_offset'] is! num ||
              chunk['compressed_length'] is! num) {
            chunksValid = false;
            break;
          }
          final end = (chunk['compressed_offset'] as num).toInt() +
              (chunk['compressed_length'] as num).toInt();
          if (end > chunkEnd) chunkEnd = end;
        }
        if (chunksValid && chunkEnd == await pack.length()) {
          final migrated = Map<String, dynamic>.from(index)
            ..['format'] = 1
            ..['schema_version'] = 4
            ..['pack_bytes'] = chunkEnd;
          return _GanjoorIndexState(
            compatible: true,
            migrated: true,
            detail: 'شاخص قدیمی گنجور (format ${format ?? 'نامشخص'}، '
                'schema v${schemaVersion ?? 'نامشخص'}) از همان پک '
                'دانلودشده به format 1 و schema v4 مهاجرت داده شد',
            raw: utf8.encode(jsonEncode(migrated)),
            index: migrated,
          );
        }
      }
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
    if (packBytes == null || !filesOk || !chunksOk) {
      return _GanjoorIndexState(
        compatible: false,
        detail: 'شاخص گنجور ناقص است',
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

    // An old Ganjoor index (pre format 1 / schema v4, as left on a
    // phone by an older app version) is migrated above from the same
    // downloaded pack. If it cannot be migrated, the pack is refreshed
    // automatically. There is no fallback or degraded answer: Dey
    // either runs with the whole dictionary + Ganjoor database or the
    // query fails explicitly.
    var state = await _readIndex();
    var ganjoorStatus = state.migrated ? 'migrated' : 'ok';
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
          throw StateError(
            '${state.detail}؛ تازه‌سازی خودکار هم شاخص سازگار نیاورد. '
            'دِی بدون پایگاه کامل گنجور پاسخ نمی‌دهد.',
          );
        }
      } on StateError {
        rethrow;
      } catch (e) {
        throw StateError(
          '${state.detail}؛ تازه‌سازی خودکار ناموفق بود: $e. '
          'دِی بدون پایگاه کامل گنجور پاسخ نمی‌دهد.',
        );
      }
    }

    // Always expand the currently installed (or migrated) index. The
    // previous implementation only created this file once, leaving
    // stale pre-v1/pre-v4 JSON in filesDir after the app's compressed
    // index had been updated.
    final indexFile = File('$dir/dey-ganjoor-index.json');
    final raw = state.raw!;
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

    // The word side must be the whole downloaded Souren word database
    // (1,117,282 words), exactly like the Ganjoor side is the whole
    // downloaded pack. An upgraded install that only has the old
    // bundled-dataset database downloads the full database here, on
    // first use; if that fails the query fails explicitly. Dey never
    // answers from the bundled 552-entry dataset.
    if (!await WordPack.isInstalled()) {
      try {
        await WordPack.downloadAndInstall();
      } catch (e) {
        throw StateError(
          'دانلود دیتابیس کامل لغت سورن ناموفق بود: $e. '
          'دِی بدون پایگاه کامل لغت پاسخ نمی‌دهد.',
        );
      }
    }
    final wordDbFile = await WordPack.installedFile;

    final modelRoot = '$dir/dey-brain/1.0.0/dey_brain_pack';
    final cache = '$dir/dey-search-index.sqlite';
    final encoded = await _channel.invokeMethod<String>('run', {
      'task': task,
      'modelRoot': modelRoot,
      'ganjoorIndex': indexFile.path,
      'ganjoorPack': pack.path,
      'wordDb': wordDbFile.path,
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
