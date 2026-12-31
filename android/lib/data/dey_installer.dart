import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import 'store.dart';

class DeyInstaller {
  static const version = '1.0.0';
  static const expectedBytes = 6590319;
  static const expectedSha256 =
      '823cf33b00a186e0d299a2cec31733df6dd9155cb85d7a4114921a6042d22938';
  static const downloadUrl =
      'https://github.com/AliAsgharPZ/Souren/releases/download/dey-brain-v1.0.0/dey-brain-souren-1.0.0.zip';

  static Future<Directory> get installDirectory async {
    final root = Directory('${await SharedFiles.dir()}/dey-brain');
    return Directory('${root.path}/$version');
  }

  static Future<bool> isInstalled() async {
    try {
      final dir = await installDirectory;
      final marker = File('${dir.path}/dey_brain_pack/manifest.json');
      final state = await SharedFiles.readJson('dey_brain_install.json');
      return await marker.exists() && state?['version'] == version &&
          state?['sha256'] == expectedSha256;
    } catch (_) {
      return false;
    }
  }

  static Future<void> downloadAndInstall({
    required void Function(int received, int total) onProgress,
  }) async {
    final root = Directory('${await SharedFiles.dir()}/dey-brain');
    await root.create(recursive: true);
    final archiveFile = File('${root.path}/dey-brain-$version.zip.part');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    try {
      var offset = await archiveFile.exists() ? await archiveFile.length() : 0;
      if (offset > expectedBytes) {
        await archiveFile.delete();
        offset = 0;
      }
      final request = await client.getUrl(Uri.parse(downloadUrl));
      if (offset > 0) request.headers.set(HttpHeaders.rangeHeader, 'bytes=$offset-');
      final response = await request.close().timeout(const Duration(minutes: 2));
      if (response.statusCode != HttpStatus.ok &&
          response.statusCode != HttpStatus.partialContent) {
        throw HttpException('Dey archive download failed: HTTP ${response.statusCode}');
      }
      if (offset > 0 && response.statusCode != HttpStatus.partialContent) {
        await archiveFile.writeAsBytes(const [], flush: true);
        offset = 0;
      }
      final total = expectedBytes;
      var received = offset;
      final sink = archiveFile.openWrite(mode: offset > 0 ? FileMode.append : FileMode.write);
      try {
        await for (final part in response) {
          sink.add(part);
          received += part.length;
          onProgress(received, total);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (received != expectedBytes || await archiveFile.length() != expectedBytes) {
        throw FormatException('Dey archive size mismatch: expected $expectedBytes, got $received');
      }

      final bytes = await archiveFile.readAsBytes();
      final actualHash = sha256.convert(bytes).toString();
      if (actualHash != expectedSha256) {
        throw FormatException('Dey archive SHA256 mismatch: $actualHash');
      }

      final archive = ZipDecoder().decodeBytes(bytes, verify: true);
      final files = <String, List<int>>{};
      for (final item in archive.files) {
        if (!item.isFile) continue;
        final name = item.name.replaceAll('\\', '/');
        if (name.startsWith('/') || name.split('/').contains('..')) {
          throw FormatException('Unsafe path in Dey archive: $name');
        }
        files[name] = (item.content as List).cast<int>();
      }
      final manifestBytes = files['dey_brain_pack/manifest.json'];
      if (manifestBytes == null) {
        throw const FormatException('Dey archive has no embedded manifest.json');
      }
      final manifest = jsonDecode(utf8.decode(manifestBytes)) as Map<String, dynamic>;
      if (manifest['version'] != version || manifest['database_inside_pack'] != 0) {
        throw const FormatException('Unsupported Dey manifest or bundled database detected');
      }
      final listed = manifest['files'];
      if (listed is! List || listed.isEmpty) {
        throw const FormatException('Dey manifest file list is empty');
      }

      final stage = Directory('${root.path}/.$version.installing');
      final target = await installDirectory;
      final backup = Directory('${root.path}/.$version.previous');
      if (await stage.exists()) await stage.delete(recursive: true);
      await stage.create(recursive: true);
      for (final row in listed) {
        if (row is! Map) throw const FormatException('Invalid Dey manifest file row');
        final relative = row['path']?.toString() ?? '';
        if (relative.isEmpty || relative.startsWith('/') ||
            relative.split('/').contains('..')) {
          throw FormatException('Unsafe manifest path: $relative');
        }
        final archivePath = 'dey_brain_pack/$relative';
        final content = files[archivePath];
        if (content == null) throw FormatException('Missing Dey file: $archivePath');
        final expectedLength = (row['bytes'] as num).toInt();
        final expectedHash = row['sha256']?.toString();
        if (content.length != expectedLength ||
            sha256.convert(content).toString() != expectedHash) {
          throw FormatException('Dey file integrity check failed: $relative');
        }
        final output = File('${stage.path}/dey_brain_pack/$relative');
        await output.parent.create(recursive: true);
        await output.writeAsBytes(content, flush: true);
      }
      await File('${stage.path}/dey_brain_pack/manifest.json')
          .writeAsBytes(manifestBytes, flush: true);

      if (await backup.exists()) await backup.delete(recursive: true);
      final hadTarget = await target.exists();
      if (hadTarget) await target.rename(backup.path);
      try {
        await stage.rename(target.path);
      } catch (_) {
        if (await target.exists()) await target.delete(recursive: true);
        if (hadTarget && await backup.exists()) await backup.rename(target.path);
        rethrow;
      }
      if (await backup.exists()) await backup.delete(recursive: true);
      await SharedFiles.writeJson('dey_brain_install.json', {
        'version': version,
        'sha256': expectedSha256,
        'installedAt': DateTime.now().toUtc().toIso8601String(),
      });
      if (await archiveFile.exists()) await archiveFile.delete();
    } finally {
      client.close(force: true);
    }
  }
}
