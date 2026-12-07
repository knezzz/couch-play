import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

// Works from apps/tv or from the repo root.
final _dir = Directory('assets/ideja').existsSync() ? Directory('assets/ideja') : Directory('apps/tv/assets/ideja');

void main() {
  test('every_ideja_pack_parses_and_no_entry_repeats_across_packs', () {
    final ids = <String>{};
    final seen = <String>{};
    for (final f in _dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      final m = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      // The parsers enforce the minimum counts and no repeats within a pack.
      final entries = m.containsKey('problems')
          ? IdejaProblemPack.fromJson(m).problems
          : IdejaWordPack.fromJson(m).words;
      final id = m['id'] as String;
      ids.add(id);
      expect(f.uri.pathSegments.last, '$id.json');
      for (final e in entries) {
        expect(seen.add(e.toLowerCase()), isTrue, reason: '$id: "$e" is in another pack');
      }
    }
    expect(ids.where((id) => id.startsWith('ideja-problemi-')).length, greaterThanOrEqualTo(2));
    expect(ids.where((id) => id.startsWith('ideja-rijeci-')).length, greaterThanOrEqualTo(2));
  });
}
