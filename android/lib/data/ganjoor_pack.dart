import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:zstandard/zstandard.dart';

import 'store.dart';

/// On-demand reader for the independently-compressed Ganjoor content pack.
///
/// The pack remains compressed in filesDir. A request reads only the indexed
/// Zstandard frame that contains the requested JSON file; one decoded frame
/// is retained in memory and replaced when another frame is needed.
class GanjoorPack {
  static const _releaseBase =
      'https://github.com/AliAsgharPZ/Souren/releases/download/ganjoor-pack-latest';
  static const _indexName = 'souren-ganjoor-index.json.zst';
  static const _packName = 'souren-ganjoor-pack.bin';
  static const _indexUrl = '$_releaseBase/$_indexName';
  static const _packUrl = '$_releaseBase/$_packName';

  static final Zstandard _zstandard = Zstandard();
  static Map<String, dynamic>? _index;
  static int? _cachedChunkId;
  static Uint8List? _cachedChunk;

  static Future<Map<String, dynamic>?> _loadIndex() async {
    if (_index != null) return _index;
    final file = await SharedFiles.file(_indexName);
    if (!await file.exists()) return null;
    final compressed = await file.readAsBytes();
    final decoded = await _zstandard.decompress(compressed);
    if (decoded == null) {
      throw const FormatException('Ganjoor index decompression failed');
    }
    final index = jsonDecode(utf8.decode(decoded)) as Map<String, dynamic>;
    if (index['files'] is! Map ||
        (index['files'] as Map).isEmpty ||
        index['chunks'] is! List ||
        (index['chunks'] as List).isEmpty) {
      return null;
    }
    if (index['format'] != 1 ||
        index['schema_version'] is! num ||
        (index['schema_version'] as num).toInt() < 4) {
      // Migrate an old index header in memory from the same downloaded
      // pack when its chunk table exactly covers the pack file.
      var chunkEnd = 0;
      for (final chunk in index['chunks'] as List) {
        if (chunk is! Map ||
            chunk['compressed_offset'] is! num ||
            chunk['compressed_length'] is! num) {
          return null;
        }
        final end = (chunk['compressed_offset'] as num).toInt() +
            (chunk['compressed_length'] as num).toInt();
        if (end > chunkEnd) chunkEnd = end;
      }
      final pack = await SharedFiles.file(_packName);
      if (!await pack.exists() || chunkEnd != await pack.length()) {
        return null;
      }
      index['format'] = 1;
      index['schema_version'] = 4;
      index['pack_bytes'] = chunkEnd;
    }
    if (index['pack_bytes'] is! num) return null;
    _index = index;
    return index;
  }

  static Future<bool> isInstalled() async {
    try {
      final index = await _loadIndex();
      if (index == null) return false;
      final pack = await SharedFiles.file(_packName);
      if (!await pack.exists()) return false;
      return await pack.length() == (index['pack_bytes'] as num).toInt();
    } catch (_) {
      return false;
    }
  }

  static Future<int> storedBytes() async {
    final index = await _loadIndex();
    if (index == null) return 0;
    final indexFile = await SharedFiles.file(_indexName);
    final packFile = await SharedFiles.file(_packName);
    final indexBytes = await indexFile.exists() ? await indexFile.length() : 0;
    final packBytes = await packFile.exists() ? await packFile.length() : 0;
    return indexBytes + packBytes;
  }

  /// Downloads to temporary files and swaps them into place only after the
  /// complete pack has arrived. [onProgress] reports bytes received and total.
  static Future<void> download({
    void Function(int received, int total)? onProgress,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final indexRequest = await client.getUrl(Uri.parse(_indexUrl));
      final indexResponse = await indexRequest.close().timeout(
        const Duration(seconds: 45),
      );
      if (indexResponse.statusCode != HttpStatus.ok) {
        throw HttpException('Index download failed: HTTP ${indexResponse.statusCode}');
      }
      final indexBytes = await indexResponse.fold<List<int>>(
        <int>[],
        (buffer, part) => buffer..addAll(part),
      );
      final decodedIndex = await _zstandard.decompress(
        Uint8List.fromList(indexBytes),
      );
      if (decodedIndex == null) {
        throw const FormatException('Downloaded Ganjoor index is corrupt');
      }
      final index = jsonDecode(utf8.decode(decodedIndex)) as Map<String, dynamic>;
      if (index['format'] != 1 ||
          index['schema_version'] is! num ||
          (index['schema_version'] as num).toInt() < 4 ||
          index['pack_bytes'] is! num ||
          index['files'] is! Map ||
          index['chunks'] is! List) {
        throw const FormatException('Unsupported or incomplete Ganjoor schema-v4 pack index');
      }
      final expectedBytes = (index['pack_bytes'] as num).toInt();

      final packFile = await SharedFiles.file(_packName);
      final indexFile = await SharedFiles.file(_indexName);
      final packTemp = File('${packFile.path}.download');
      final indexTemp = File('${indexFile.path}.download');
      if (await packTemp.exists()) await packTemp.delete();
      if (await indexTemp.exists()) await indexTemp.delete();
      final packRequest = await client.getUrl(Uri.parse(_packUrl));
      final packResponse = await packRequest.close().timeout(
        const Duration(seconds: 60),
      );
      if (packResponse.statusCode != HttpStatus.ok) {
        throw HttpException('Pack download failed: HTTP ${packResponse.statusCode}');
      }
      final total = packResponse.contentLength > 0
          ? packResponse.contentLength
          : expectedBytes;
      var received = 0;
      var lastProgressReport = 0;
      final sink = packTemp.openWrite();
      try {
        await for (final part in packResponse) {
          sink.add(part);
          received += part.length;
          if (received - lastProgressReport >= 512 * 1024 ||
              received == total) {
            onProgress?.call(received, total);
            lastProgressReport = received;
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (received != expectedBytes || await packTemp.length() != expectedBytes) {
        throw const FormatException('Downloaded Ganjoor pack size mismatch');
      }

      await indexTemp.writeAsBytes(indexBytes, flush: true);

      // Keep the previous working corpus until the new one is fully received.
      // Roll back both files if either rename fails during the pair swap.
      final packBackup = File('${packFile.path}.previous');
      final indexBackup = File('${indexFile.path}.previous');
      if (await packBackup.exists()) await packBackup.delete();
      if (await indexBackup.exists()) await indexBackup.delete();
      final hadPack = await packFile.exists();
      final hadIndex = await indexFile.exists();
      if (hadPack) await packFile.rename(packBackup.path);
      if (hadIndex) await indexFile.rename(indexBackup.path);
      try {
        await packTemp.rename(packFile.path);
        await indexTemp.rename(indexFile.path);
      } catch (_) {
        if (await packFile.exists()) await packFile.delete();
        if (await indexFile.exists()) await indexFile.delete();
        if (hadPack && await packBackup.exists()) {
          await packBackup.rename(packFile.path);
        }
        if (hadIndex && await indexBackup.exists()) {
          await indexBackup.rename(indexFile.path);
        }
        rethrow;
      }
      if (await packBackup.exists()) await packBackup.delete();
      if (await indexBackup.exists()) await indexBackup.delete();
      _index = index;
      _cachedChunkId = null;
      _cachedChunk = null;
      // Remove legacy per-poem/API JSON caches; the pack is now the canonical
      // local source and retaining expanded copies would waste device storage.
      final directory = Directory(await SharedFiles.dir());
      if (await directory.exists()) {
        await for (final entity in directory.list(followLinks: false)) {
          if (entity is File &&
              entity.path.split(Platform.pathSeparator).last.startsWith('ganjoor_')) {
            await entity.delete();
          }
        }
      }
    } catch (_) {
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> remove() async {
    for (final name in [_indexName, _packName]) {
      final file = await SharedFiles.file(name);
      if (await file.exists()) await file.delete();
    }
    _index = null;
    _cachedChunkId = null;
    _cachedChunk = null;
  }

  static Future<Uint8List> _readChunk(
    Map<String, dynamic> index,
    int chunkId,
  ) async {
    if (_cachedChunkId == chunkId && _cachedChunk != null) {
      return _cachedChunk!;
    }
    final chunks = index['chunks'] as List;
    if (chunkId < 0 || chunkId >= chunks.length) {
      throw const FormatException('Invalid Ganjoor chunk reference');
    }
    final chunk = Map<String, dynamic>.from(chunks[chunkId] as Map);
    final pack = await SharedFiles.file(_packName);
    final file = await pack.open();
    late final Uint8List compressed;
    try {
      await file.setPosition(
        (chunk['compressed_offset'] as num).toInt(),
      );
      final bytes = await file.read(
        (chunk['compressed_length'] as num).toInt(),
      );
      if (bytes.length != (chunk['compressed_length'] as num).toInt()) {
        throw const FormatException('Incomplete Ganjoor frame in pack');
      }
      compressed = Uint8List.fromList(bytes);
    } finally {
      await file.close();
    }
    final decoded = await _zstandard.decompress(compressed);
    if (decoded == null ||
        decoded.length != (chunk['raw_length'] as num).toInt()) {
      throw const FormatException('Ganjoor frame decompression failed');
    }
    _cachedChunkId = chunkId;
    _cachedChunk = decoded;
    return decoded;
  }

  /// Returns any decoded JSON value (object, array, string, number, etc.).
  /// Ganjoor schema-v4 reference files such as people.json and
  /// literary-devices.json are top-level arrays, unlike poem files.
  static Future<dynamic> readValue(String path) async {
    final index = await _loadIndex();
    if (index == null) return null;
    final files = index['files'] as Map<String, dynamic>;
    final rawRecord = files[path];
    if (rawRecord is! Map) return null;
    final record = Map<String, dynamic>.from(rawRecord);
    final chunkId = (record['chunk'] as num).toInt();
    final offset = (record['offset'] as num).toInt();
    final length = (record['length'] as num).toInt();
    final chunk = await _readChunk(index, chunkId);
    if (offset < 0 || length < 0 || offset + length > chunk.length) {
      throw const FormatException('Ganjoor source range is out of bounds');
    }
    final bytes = chunk.sublist(offset, offset + length);
    return jsonDecode(utf8.decode(bytes));
  }

  /// Backward-compatible object reader used by poem, poet and category pages.
  static Future<Map<String, dynamic>?> readJson(String path) async {
    final value = await readValue(path);
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }
}
