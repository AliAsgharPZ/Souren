import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show MethodChannel;

import 'store.dart';

/// The full Souren word database Dey answers from.
///
/// This is the same snapshot published on the repository's
/// `data/word-database` branch (pinned by commit below): 1,117,282 words
/// and 627,234 meanings in one SQLite file, zstd-compressed and split
/// into three parts because of GitHub's per-file size limit. The app
/// downloads the parts, verifies every part and the reassembled archive
/// by SHA-256, stream-decompresses it natively (the 768 MB SQLite file
/// never sits in memory), verifies the decompressed file by size and
/// SHA-256, and only then swaps it into place. There is no bundled or
/// partial word database fallback for Dey: without this file Dey fails
/// explicitly instead of answering from a smaller dataset.
class WordPack {
  static const _channel = MethodChannel('souren/dey');

  static const snapshotCommit =
      '87905642e5f4de61748d2dd15e2b19934d22a82e';
  static const _baseUrl =
      'https://raw.githubusercontent.com/AliAsgharPZ/Souren/'
      '$snapshotCommit/data/word-db';

  static const fileName = 'souren-words-full.sqlite';
  static const _markerName = 'word_pack_install.json';

  static const wordCount = 1117282;
  static const meaningCount = 627234;

  static const compressedBytes = 137626228;
  static const compressedSha256 =
      'f77fb8000bb59684c8b565833ee801c729a4c618d76bd6dc46bd3683f969c6a5';
  static const sqliteBytes = 768765952;
  static const sqliteSha256 =
      '65f718eb96633378263ee729acc00d8e1916fa029d8b5109e1f22ea85c41aeac';

  static const _parts = <({String name, int bytes, String sha256})>[
    (
      name: 'souren-merged.sqlite.zst.part-00',
      bytes: 47185920,
      sha256:
          '3bbe3e280208741cc822f1ba06db1f606b28868d653bb2b859621f03afdff486',
    ),
    (
      name: 'souren-merged.sqlite.zst.part-01',
      bytes: 47185920,
      sha256:
          '270638188ca1893ec994c2d544b5f58274f8c1de9847cfa75b81e7a51b69784c',
    ),
    (
      name: 'souren-merged.sqlite.zst.part-02',
      bytes: 43254388,
      sha256:
          '4b0a5cbc69bd24ce125fa0e9391168bb2e70fe9f39b0a9d65b72f598c28aaa87',
    ),
  ];

  static Future<File> get installedFile => SharedFiles.file(fileName);

  static Future<bool> isInstalled() async {
    try {
      final file = await installedFile;
      if (!await file.exists() || await file.length() != sqliteBytes) {
        return false;
      }
      final marker = await SharedFiles.readJson(_markerName);
      return marker?['commit'] == snapshotCommit &&
          marker?['sqliteBytes'] == sqliteBytes &&
          marker?['sqliteSha256'] == sqliteSha256 &&
          marker?['wordCount'] == wordCount;
    } catch (_) {
      return false;
    }
  }

  static Future<void> downloadAndInstall({
    void Function(int received, int total)? onProgress,
  }) async {
    final target = await installedFile;
    final archive = File('${target.path}.zst.download');
    final stage = File('${target.path}.installing');
    final backup = File('${target.path}.previous');
    for (final file in [archive, stage]) {
      if (await file.exists()) await file.delete();
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    try {
      var received = 0;
      final wholeDigest = _DigestCollector();
      final wholeSink = sha256.startChunkedConversion(wholeDigest);
      final sink = archive.openWrite();
      try {
        for (final part in _parts) {
          final request =
              await client.getUrl(Uri.parse('$_baseUrl/${part.name}'));
          final response =
              await request.close().timeout(const Duration(minutes: 2));
          if (response.statusCode != HttpStatus.ok) {
            throw HttpException(
              'Word database part download failed: '
              'HTTP ${response.statusCode} (${part.name})',
            );
          }
          final partDigest = _DigestCollector();
          final partSink = sha256.startChunkedConversion(partDigest);
          var partReceived = 0;
          await for (final chunk in response) {
            sink.add(chunk);
            partSink.add(chunk);
            wholeSink.add(chunk);
            partReceived += chunk.length;
            received += chunk.length;
            onProgress?.call(received, compressedBytes);
          }
          partSink.close();
          if (partReceived != part.bytes ||
              partDigest.digest.toString() != part.sha256) {
            throw FormatException(
              'Word database part integrity check failed: ${part.name} '
              '(bytes $partReceived/${part.bytes}, '
              'sha256 ${partDigest.digest})',
            );
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
        wholeSink.close();
      }
      if (received != compressedBytes ||
          await archive.length() != compressedBytes ||
          wholeDigest.digest.toString() != compressedSha256) {
        throw FormatException(
          'Word database archive integrity check failed: '
          'bytes $received/$compressedBytes, '
          'sha256 ${wholeDigest.digest}',
        );
      }

      // Stream-decompress natively; the result is hashed while it is
      // written, so neither the archive nor the SQLite file is ever
      // loaded into memory as a whole.
      final decoded = await _channel.invokeMapMethod<String, dynamic>(
        'decompressZstdFile',
        {'input': archive.path, 'output': stage.path},
      );
      final decodedBytes = (decoded?['bytes'] as num?)?.toInt();
      final decodedSha = decoded?['sha256']?.toString();
      if (decodedBytes != sqliteBytes || decodedSha != sqliteSha256) {
        throw FormatException(
          'Word database decompression integrity check failed: '
          'bytes $decodedBytes/$sqliteBytes, sha256 $decodedSha',
        );
      }

      if (await backup.exists()) await backup.delete();
      final hadTarget = await target.exists();
      if (hadTarget) await target.rename(backup.path);
      try {
        await stage.rename(target.path);
      } catch (_) {
        if (await target.exists()) await target.delete();
        if (hadTarget && await backup.exists()) {
          await backup.rename(target.path);
        }
        rethrow;
      }
      if (await backup.exists()) await backup.delete();
      await SharedFiles.writeJson(_markerName, {
        'commit': snapshotCommit,
        'compressedBytes': compressedBytes,
        'compressedSha256': compressedSha256,
        'sqliteBytes': sqliteBytes,
        'sqliteSha256': sqliteSha256,
        'wordCount': wordCount,
        'meaningCount': meaningCount,
        'installedAt': DateTime.now().toUtc().toIso8601String(),
      });
    } finally {
      client.close(force: true);
      if (await archive.exists()) await archive.delete();
      if (await stage.exists()) await stage.delete();
    }
  }
}

class _DigestCollector implements Sink<Digest> {
  Digest? _digest;

  Digest get digest {
    final value = _digest;
    if (value == null) throw StateError('Digest was not produced');
    return value;
  }

  @override
  void add(Digest data) => _digest = data;

  @override
  void close() {}
}
