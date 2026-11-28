import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'ganjoor_pack.dart';

/// Schema-v4 Ganjoor reference data. The compressed offline pack is the
/// primary source; jsDelivr is used only when the pack is not installed.
class GanjoorMetadata {
  static const _base =
      'https://cdn.jsdelivr.net/gh/ganjoor/ganjoor-data@main/';
  static final Map<String, Future<List<Map<String, dynamic>>>> _cache = {};
  static Future<Map<String, dynamic>>? _poemContext;

  static int _id(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? -1;

  static Future<dynamic> _fetchJson(String path) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.getUrl(Uri.parse('$_base$path'));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 25));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('Ganjoor metadata HTTP ${response.statusCode}');
      }
      return jsonDecode(await utf8.decoder.bind(response).join());
    } finally {
      client.close(force: true);
    }
  }

  static Future<Map<String, dynamic>> _loadPoemContextCatalog() async {
    try {
      final packed = await GanjoorPack.readValue('catalog/poem-context.json');
      if (packed is Map) return Map<String, dynamic>.from(packed);
    } catch (_) {
      // The app may be using the online corpus before the offline pack is installed.
    }

    final manifest = await _fetchJson('manifest.json') as Map<String, dynamic>;
    final shardSize = (manifest['PersonIndexShardSize'] as num?)?.toInt() ?? 500;
    final personRows = await people();
    final maxPersonId = personRows.fold<int>(
      0,
      (maxId, row) => _id(row['Id']) > maxId ? _id(row['Id']) : maxId,
    );
    final shardCount = maxPersonId ~/ shardSize + 1;
    final shards = await Future.wait(
      List.generate(shardCount, (bucket) => _fetchJson('index/person-tags/$bucket.json')),
    );
    final geoTags = await _fetchJson('geotags.json');
    final catalog = <String, Map<String, List<Map<String, dynamic>>>>{};

    Map<String, List<Map<String, dynamic>>> bucketFor(dynamic poemId, dynamic index) {
      final key = '${_id(poemId)}:${_id(index)}';
      return catalog.putIfAbsent(key, () => {'people': [], 'places': []});
    }

    for (var bucket = 0; bucket < shards.length; bucket++) {
      final shard = shards[bucket];
      if (shard is! Map) continue;
      for (final entry in shard.entries) {
        final personId = int.tryParse(entry.key.toString());
        if (personId == null || entry.value is! List) continue;
        for (final mention in entry.value as List) {
          if (mention is! Map) continue;
          bucketFor(mention['PoemId'], mention['CoupletIndex'])['people']!.add({
            'PersonId': personId,
            'PersonMention': mention['PersonMention'],
          });
        }
      }
    }
    if (geoTags is List) {
      for (final tag in geoTags.whereType<Map>()) {
        final place = Map<String, dynamic>.from(tag)
          ..remove('PoemId')
          ..remove('CoupletIndex');
        bucketFor(tag['PoemId'], tag['CoupletIndex'])['places']!.add(place);
      }
    }
    return catalog.map((key, value) => MapEntry(key, value));
  }

  static Future<Map<String, dynamic>> contextForCouplet(
    int poemId,
    int coupletIndex,
  ) {
    _poemContext ??= _loadPoemContextCatalog();
    return _poemContext!.then((catalog) {
      final whole = catalog['$poemId:-1'];
      final exact = catalog['$poemId:$coupletIndex'];
      final wholeMap = whole is Map ? Map<String, dynamic>.from(whole) : <String, dynamic>{};
      final exactMap = exact is Map ? Map<String, dynamic>.from(exact) : <String, dynamic>{};
      return <String, dynamic>{
        'people': [...(wholeMap['people'] as List? ?? const []), ...(exactMap['people'] as List? ?? const [])],
        'places': [...(wholeMap['places'] as List? ?? const []), ...(exactMap['places'] as List? ?? const [])],
      };
    });
  }

  static Future<List<Map<String, dynamic>>> _load(String path) {
    return _cache.putIfAbsent(path, () async {
      try {
        final packed = await GanjoorPack.readValue(path);
        if (packed is List) {
          return packed.whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList(growable: false);
        }
      } catch (_) {
        // Continue with the online source if the optional pack is unavailable.
      }
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 12);
      try {
        final request = await client.getUrl(Uri.parse('$_base$path'));
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        final response = await request.close().timeout(
          const Duration(seconds: 25),
        );
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw HttpException('Ganjoor metadata HTTP ${response.statusCode}');
        }
        final decoded = jsonDecode(await utf8.decoder.bind(response).join());
        if (decoded is! List) {
          throw const FormatException('Ganjoor metadata must be a JSON array');
        }
        return decoded.whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList(growable: false);
      } finally {
        client.close(force: true);
      }
    });
  }

  static Future<List<Map<String, dynamic>>> devices() =>
      _load('literary-devices.json');
  static Future<List<Map<String, dynamic>>> concepts() =>
      _load('literary-concepts.json');
  static Future<List<Map<String, dynamic>>> people() => _load('people.json');
  static Future<List<Map<String, dynamic>>> locations() =>
      _load('locations.json');
  static Future<List<Map<String, dynamic>>> relations() =>
      _load('person-relations.json');
  static Future<List<Map<String, dynamic>>> affiliations() =>
      _load('person-affiliations.json');
  static Future<List<Map<String, dynamic>>> sources() =>
      _load('literary-sources.json');
}

/// Renders the literary and historical annotations attached to one couplet.
/// All IDs are resolved against the official Ganjoor dictionaries; no
/// annotation text or interpretation is invented by Souren.
class GanjoorCoupletAnnotations extends StatelessWidget {
  final List<Map<String, dynamic>> literaryTags;
  final List<Map<String, dynamic>> contextTags;
  final List<String> lines;
  final int poemId;
  final int coupletIndex;

  const GanjoorCoupletAnnotations({
    super.key,
    this.literaryTags = const [],
    this.contextTags = const [],
    required this.lines,
    required this.poemId,
    required this.coupletIndex,
  });

  static int _id(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? -1;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FutureBuilder<List<dynamic>>(
      future: Future.wait([
        GanjoorMetadata.devices(),
        GanjoorMetadata.concepts(),
        GanjoorMetadata.people(),
        GanjoorMetadata.locations(),
        GanjoorMetadata.sources(),
        GanjoorMetadata.relations(),
        GanjoorMetadata.affiliations(),
        GanjoorMetadata.contextForCouplet(poemId, coupletIndex),
      ]),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();
        final devices = {for (final row in snapshot.data![0]) _id(row['Id']): row};
        final concepts = {for (final row in snapshot.data![1]) _id(row['Id']): row};
        final people = {for (final row in snapshot.data![2]) _id(row['Id']): row};
        final locations = {for (final row in snapshot.data![3]) _id(row['Id']): row};
        final sources = {
          for (final row in snapshot.data![4])
            row['Key']?.toString() ?? '': row,
        };
        final relations = snapshot.data![5];
        final affiliations = snapshot.data![6];
        final sections = <Widget>[];

        for (final tag in literaryTags) {
          final device = devices[_id(tag['DeviceId'])];
          if (device == null) continue;
          final slots = (device['Slots'] as List? ?? const [])
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList();
          final parts = (tag['Parts'] as List? ?? const [])
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList();
          final details = <String>[];
          for (final part in parts) {
            final slotId = _id(part['SlotId']);
            Map<String, dynamic>? slot;
            for (final candidate in slots) {
              if (_id(candidate['Id']) == slotId) {
                slot = candidate;
                break;
              }
            }
            final slotName = slot?['Name']?.toString() ?? 'جزء';
            var value = part['Text']?.toString() ?? '';
            final concept = concepts[_id(part['ConceptId'])];
            if (value.isEmpty && concept != null) {
              value = concept['Name']?.toString() ?? '';
            }
            if (value.isEmpty) {
              final misra = _id(part['Misra']);
              final wordStart = _id(part['WordStart']);
              final wordEnd = _id(part['WordEnd']);
              if (misra >= 1 && misra <= lines.length &&
                  wordStart > 0 && wordEnd >= wordStart) {
                final words = lines[misra - 1].split(RegExp(r'\s+'));
                if (wordStart <= words.length) {
                  value = words.skip(wordStart - 1)
                      .take(wordEnd - wordStart + 1).join(' ');
                }
              }
            }
            if (value.isNotEmpty) details.add('$slotName: $value');
          }
          final sourceKey = tag['SourceKey']?.toString() ?? '';
          final source = sources[sourceKey];
          sections.add(
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (tag['Uncertain'] == true)
                        const Padding(
                          padding: EdgeInsets.only(left: 5),
                          child: Icon(Icons.info_outline, size: 13),
                        ),
                      Text(
                        device['Name']?.toString() ?? 'آرایهٔ ادبی',
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  if ((device['Definition']?.toString() ?? '').isNotEmpty)
                    Text(
                      device['Definition'].toString(),
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11.5, height: 1.6),
                    ),
                  for (final detail in details)
                    Text(
                      detail,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: TextStyle(color: colors.onSurface, fontSize: 11.5, height: 1.6),
                    ),
                  if (source != null)
                    Text(
                      'منبع: ${source['Name'] ?? source['Key']} · ${source['License'] ?? ''}',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(color: colors.outline, fontSize: 10),
                    ),
                ],
              ),
            ),
          );
        }

        final contextLabels = <String>[];
        final indexed = snapshot.data![7];
        final indexedPeople = (indexed['people'] as List? ?? const [])
            .whereType<Map>().map((row) => Map<String, dynamic>.from(row));
        final indexedPlaces = (indexed['places'] as List? ?? const [])
            .whereType<Map>().map((row) => Map<String, dynamic>.from(row));
        final allContextTags = [
          ...contextTags,
          ...indexedPeople.map((row) => <String, dynamic>{
            'PersonId': row['PersonId'],
            'PersonMention': row['PersonMention'],
          }),
          ...indexedPlaces.map((row) => <String, dynamic>{
            ...row,
            'LocationId': row['LocationId'],
          }),
        ];
        final seenContext = <String>{};
        for (final tag in allContextTags) {
          final key = '${tag['PersonId'] ?? ''}:${tag['LocationId'] ?? ''}:${tag['Date'] ?? tag['LunarYear'] ?? ''}';
          if (!seenContext.add(key)) continue;
          final person = people[_id(tag['PersonId'])];
          final location = locations[_id(tag['LocationId'])];
          if (person != null) {
            final mention = tag['PersonMention']?.toString();
            final mentionLabel = mention == 'Participant' ? ' (شخصیتِ حاضر در روایت)' :
                mention == 'Allusion' ? ' (اشاره)' : '';
            contextLabels.add('شخص: ${person['Name'] ?? 'نامشخص'}$mentionLabel');
            final description = person['Description']?.toString();
            if (description != null && description.trim().isNotEmpty) {
              contextLabels.add(description.trim());
            }
            final birth = person['BirthYearInLHijri'];
            final death = person['DeathYearInLHijri'];
            if ((birth is num && birth != 0) || (death is num && death != 0)) {
              final birthLabel = birth is num && birth != 0 ? 'حدود ${birth.toString()}' : '؟';
              final deathLabel = death is num && death != 0 ? death.toString() : '؟';
              contextLabels.add('زندگی: $birthLabel تا $deathLabel قمری');
            }
            final personId = _id(person['Id']);
            final related = <String>[];
            for (final row in [...relations, ...affiliations]) {
              final first = _id(row['Person1Id']);
              final second = _id(row['Person2Id']);
              if (first != personId && second != personId) continue;
              final evidence = (row['Evidence'] as List? ?? const [])
                  .whereType<Map>();
              final attestedHere = evidence.any((item) =>
                  _id(item['PoemId']) == poemId &&
                  (_id(item['CoupletIndex']) == coupletIndex ||
                   _id(item['CoupletIndex']) == -1));
              if (!attestedHere) continue;
              final other = people[first == personId ? second : first];
              if (other == null) continue;
              final rawType = (row['RelationType'] ?? row['AffiliationType'] ?? '').toString();
              const typeNames = {
                'Parent': 'والد/فرزند', 'Sibling': 'خواهر یا برادر',
                'Spouse': 'همسر', 'Ancestor': 'نیا',
                'Minister': 'وزیر', 'Patron': 'حامی', 'Panegyrized': 'ممدوح',
                'Rival': 'رقیب', 'Courtier': 'درباری', 'Champion': 'پهلوان',
                'Advisor': 'مشاور', 'Killer': 'کشنده', 'Other': 'ارتباط دیگر',
              };
              related.add('${typeNames[rawType] ?? rawType}: ${other['Name'] ?? ''}');
              if (related.length >= 3) break;
            }
            contextLabels.addAll(related);
          }
          if (location != null) {
            contextLabels.add('مکان: ${location['Name'] ?? 'نامشخص'}');
          }
          for (final key in ['Date', 'DateText', 'HijriDate', 'GregorianDate']) {
            final value = tag[key]?.toString();
            if (value != null && value.trim().isNotEmpty) {
              contextLabels.add('تاریخ: $value');
            }
          }
          final lunarYear = tag['LunarYear'];
          final lunarMonth = tag['LunarMonth'];
          final solarYear = tag['SolarYear'];
          if (lunarYear is num && lunarYear != 0) {
            contextLabels.add('تاریخ قمری: ${lunarYear.toInt()}${lunarMonth is num && lunarMonth != 0 ? '/${lunarMonth.toInt()}' : ''}');
          }
          if (solarYear is num && solarYear != 0) {
            contextLabels.add('تاریخ خورشیدی: ${solarYear.toInt()}');
          }
        }
        if (sections.isEmpty && contextLabels.isEmpty) {
          return const SizedBox.shrink();
        }
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 9),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest.withValues(alpha: .72),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.outlineVariant.withValues(alpha: .7)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (literaryTags.isNotEmpty)
                Text(
                  'آرایه‌های ادبی',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(color: colors.onSurface, fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ...sections,
              if (contextLabels.isNotEmpty) ...[
                if (sections.isNotEmpty) const SizedBox(height: 8),
                Text(
                  'اشخاص و مکان‌ها',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(color: colors.onSurface, fontSize: 11, fontWeight: FontWeight.w800),
                ),
                for (final label in contextLabels)
                  Text(
                    label,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11.5, height: 1.6),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
