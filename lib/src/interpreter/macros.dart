import '../cel/expr.dart';
import '../common/types/bool.dart';
import '../common/types/list.dart';
import '../common/types/map.dart';
import '../common/types/ref/provider.dart';
import '../common/types/ref/value.dart';
import 'activation.dart';
import 'interpretable.dart';

/// CEL's standard macros (https://github.com/google/cel-spec/blob/master/doc/langdef.md#macros):
/// `has(e.f)`, and `all`, `exists`, `exists_one`, `filter` and `map` on a list or a map's keys.
///
/// What [call] means if it is one, or null for an ordinary call.
Interpretable? planMacro(
    CallExpr call, Interpretable Function(Expr) plan, TypeAdapter adapter) {
  final args = call.args;
  if (call.target == null) {
    if (call.function != 'has' || args.length != 1) return null;
    final field = args.single;
    if (field is! SelectExpr) {
      throw FormatException('has() takes a field, such as has(request.text)');
    }
    return _Has(plan(field.operand), field.field, adapter);
  }
  final kinds = switch (call.function) {
    'all' || 'exists' || 'exists_one' || 'filter' => const {2},
    'map' => const {2, 3},
    _ => const <int>{},
  };
  if (!kinds.contains(args.length)) return null;
  final variable = args.first;
  if (variable is! IdentExpr) {
    throw FormatException('${call.function}() names its variable first');
  }
  final range = plan(call.target!);
  final body = [for (final arg in args.skip(1)) plan(arg)];
  return switch (call.function) {
    'exists' => _Quantifier(range, variable.name, body.single, true),
    'all' => _Quantifier(range, variable.name, body.single, false),
    'exists_one' => _ExistsOne(range, variable.name, body.single),
    'filter' => _Build(range, variable.name, body.single, null, adapter),
    _ => _Build(range, variable.name, body.length == 2 ? body.first : null,
        body.last, adapter),
  };
}

/// The outer names, and the loop's own variable over them.
class _Scope extends Activation {
  _Scope(this.outer, this.name, this.value);

  final Activation outer;
  final String name;
  final dynamic value;

  @override
  resolveName(namespaceName) =>
      namespaceName == name ? value : outer.resolveName(namespaceName);

  @override
  List<Object?> get props => [outer, name, value];
}

abstract class _Loop implements Interpretable {
  _Loop(this.range, this.variable);

  final Interpretable range;
  final String variable;

  /// What is looped over: a list's elements, or a map's keys.
  Iterable<Value> elements(Activation activation) {
    final value = range.evaluate(activation);
    if (value is ListValue) return value.value;
    if (value is MapValue) return value.value.keys;
    throw StateError('no_matching_overload: expected a list or a map.');
  }

  /// [activation] with the loop's variable set to [element]. A field is read from a native map.
  Activation scope(Activation activation, Value element) => _Scope(
      activation,
      variable,
      element is MapValue || element is ListValue
          ? element.convertToNative()
          : element);

  bool test(Interpretable condition, Activation activation) {
    final value = condition.evaluate(activation);
    if (value is BooleanValue) return value.value;
    throw StateError('no_matching_overload: expected boolean operand.');
  }
}

/// `exists` ([decisive] true) and `all` (false): one decisive element settles it, whatever
/// the others do, and otherwise an element that failed is the answer, as the spec says.
class _Quantifier extends _Loop {
  _Quantifier(super.range, super.variable, this.condition, this.decisive);

  final Interpretable condition;
  final bool decisive;

  @override
  Value evaluate(Activation activation) {
    Object? error;
    StackTrace? stack;
    for (final element in elements(activation)) {
      try {
        if (test(condition, scope(activation, element)) == decisive) {
          return BooleanValue(decisive);
        }
      } catch (e, s) {
        error ??= e;
        stack ??= s;
      }
    }
    if (error != null) Error.throwWithStackTrace(error, stack!);
    return BooleanValue(!decisive);
  }
}

class _ExistsOne extends _Loop {
  _ExistsOne(super.range, super.variable, this.condition);

  final Interpretable condition;

  @override
  Value evaluate(Activation activation) => BooleanValue(elements(activation)
          .where((e) => test(condition, scope(activation, e)))
          .length ==
      1);
}

/// `filter` (no [transform]) and `map` (perhaps with a [condition]).
class _Build extends _Loop {
  _Build(super.range, super.variable, this.condition, this.transform,
      this.adapter);

  final Interpretable? condition;
  final Interpretable? transform;
  final TypeAdapter adapter;

  @override
  Value evaluate(Activation activation) {
    final built = <Value>[];
    for (final element in elements(activation)) {
      final inner = scope(activation, element);
      if (condition != null && !test(condition!, inner)) continue;
      built.add(transform == null ? element : transform!.evaluate(inner));
    }
    return ListValue(built, adapter);
  }
}

class _Has implements Interpretable {
  _Has(this.operand, this.field, this.adapter);

  final Interpretable operand;
  final String field;
  final TypeAdapter adapter;

  @override
  Value evaluate(Activation activation) {
    final value = operand.evaluate(activation);
    if (value is! MapValue) {
      throw StateError('no_matching_overload: has() reads a field of a map.');
    }
    return value.contains(adapter.nativeToValue(field));
  }
}
