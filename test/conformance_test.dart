/// Runs the conformance examples of Novus' permission rules (`test/data/cel_conformance.json`), the
/// file the server's CEL engine (Google's, `cel-expr-python`) answers as written, so that this library
/// answers as Google's does.
///
/// The file is copied from `python/packages/couchbase/src/cel_conformance.json` in the novus repository.
/// Its `dart` block says what this library does not yet do: the core examples listed in `core_failing`
/// and every construct marked `pending` are skipped, with the reason, so a test that fails is a
/// regression and a skipped one is work to do. A construct done here gets its status in the novus file.
library;

import 'dart:convert';
import 'dart:io';

import 'package:cel/cel.dart';
import 'package:test/test.dart';

typedef Json = Map<String, dynamic>;

void main() {
  final ledger =
      jsonDecode(File('test/data/cel_conformance.json').readAsStringSync())
          as Json;
  final failing =
      ((ledger['dart'] as Json)['core_failing'] as List).cast<String>().toSet();
  final env = Environment.standard();

  void example(String group, Json example, {String? skip}) {
    final expression = example['expression'] as String;
    final variables = (example['variables'] as Json?) ?? <String, dynamic>{};
    final variablesText = variables.isEmpty ? '' : ' ${jsonEncode(variables)}';
    test(
      '$expression$variablesText',
      () {
        Object? run() =>
            env.makeProgram(env.compile(expression)).evaluate(variables);
        if (example['error'] == true) {
          expect(run, throwsA(anything));
        } else {
          expect(jsonEncode(run()), jsonEncode(example['result']));
        }
      },
      skip: skip,
    );
  }

  group('core language', () {
    for (final item in (ledger['core'] as List).cast<Json>()) {
      example(
        'core',
        item,
        skip: failing.contains(item['expression'])
            ? 'not yet: see dart.core_note in the ledger'
            : null,
      );
    }
  });

  for (final entry in (ledger['constructs'] as Json).entries) {
    final construct = entry.value as Json;
    final pending = construct['dart'] != 'done';
    group(entry.key, () {
      for (final item in (construct['examples'] as List).cast<Json>()) {
        example(
          entry.key,
          item,
          skip: pending ? 'pending: ${construct['dart_needs']}' : null,
        );
      }
    });
  }
}
