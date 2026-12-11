import 'package:cel/cel.dart';
import 'package:test/test.dart';

Object? run(String text, [Map<String, dynamic> data = const {}]) {
  final env = Environment.standard();
  return env.makeProgram(env.compile(text)).evaluate(data);
}

void main() {
  // (expression, what CEL's specification says; null: an error)
  const people = {
    'people': [
      {'id': 'a', 'rank': 1},
      {'id': 'b', 'rank': 3},
    ],
    'a': {
      'b': {'c': 1},
    },
  };
  for (final (text, expected) in <(String, Object?)>[
    ('[1, 2, 3].exists(x, x > 2)', true),
    ('[1, 2, 3].exists(x, x > 5)', false),
    ('[].exists(x, x > 5)', false),
    ('[].all(x, x > 5)', true),
    ('[1, 2, 3].all(x, x > 0)', true),
    ('[1, 2, 3].exists_one(x, x > 2)', true),
    ('[1, 2, 3].exists_one(x, x > 1)', false),
    ('[1, 2, 3].filter(x, x > 1).size() == 2', true),
    ('[1, 2, 3].filter(x, x > 1)[0] == 2', true),
    ('[1, 2, 3].map(x, x * 2)[2] == 6', true),
    ('[1, 2, 3].map(x, x * 2).size() == 3', true),
    ('[1, 2, 3].map(x, x > 1, x * 2)[0] == 4', true),
    ('[1, 2, 3].map(x, x > 1, x * 2).size() == 2', true),
    ("{'a': 1, 'b': 2}.exists(k, k == 'b')", true),
    ('people.exists(p, p.rank >= 3)', true),
    ('people.filter(p, p.rank > 1).size() == 1', true),
    (
      '[1, 2].exists(x, [2, 3].exists(y, y == x))',
      true
    ), // one loop inside another
    (
      '[1, 2].all(x, [2, 3].exists(x, x == 3))',
      true
    ), // an inner name hides the outer one
    ('has(a.b)', true),
    ('has(a.z)', false),
    ('has(a.b.c)', true),
    ('has(a.z.c)', null), // what holds the field is missing
    (
      '[1, 0].exists(x, 10 / x > 5)',
      true
    ), // a true element settles it, whatever fails
    ("[1, 'x'].all(x, x > 5)", false), // a false element settles it
    (
      "['x'].exists(x, x.y)",
      null
    ), // nothing settles it, so the failure is the answer
    ('[1].filter(x, x)', null), // the condition is not true or false
  ]) {
    test(text, () {
      if (expected == null) {
        expect(() => run(text, people), throwsA(anything));
      } else {
        expect(run(text, people), expected);
      }
    });
  }
}
