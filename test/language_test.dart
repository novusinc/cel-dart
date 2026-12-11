import 'package:cel/cel.dart';
import 'package:test/test.dart';

Object? run(String text, [Map<String, dynamic> data = const {}]) {
  final env = Environment.standard();
  return env.makeProgram(env.compile(text)).evaluate(data);
}

/// Faults found by comparing the library with Google's CEL on 107 expressions: each answered
/// something else than the specification says, with no error.
void main() {
  const data = {
    'a': {
      'b': [
        {'c': 9},
      ],
    },
    'n': 5,
  };
  for (final (text, expected) in <(String, Object?)>[
    // Negation: an even number of `!` or `-` cancels out.
    ('!!true', true),
    ('!!!true', false),
    ('-n', -5),
    ('-(-n)', 5),
    ('-n + 7', 2),
    // Equality is by what lists and maps hold, whichever order a map was written in.
    ('[1, 2] == [1, 2]', true),
    ('[1, 2] != [1, 2]', false),
    ('[1, 2] == [2, 1]', false),
    ('[] == []', true),
    ("{'a': 1, 'b': 2} == {'b': 2, 'a': 1}", true),
    ("{'a': 1} == {'a': 2}", false),
    ('[1, 2, 3].filter(x, x > 1) == [2, 3]', true),
    ('[1, 2, 3].map(x, x * 2) == [2, 4, 6]', true),
    ('[[1], [2]].exists(l, l == [2])', true),
    // Escapes in strings, and raw strings that have none.
    (r"'it\'s'", "it's"),
    (r'"say \"hi\""', 'say "hi"'),
    (r"size('\n')", 1),
    (r"size(r'\n')", 2),
    (r"'\x41B'", 'AB'),
    // A field of something indexed.
    ('a.b[0].c', 9),
    ("{'k': {'z': 1}}['k'].z", 1),
  ]) {
    test(text, () => expect(run(text, data), expected));
  }
}
