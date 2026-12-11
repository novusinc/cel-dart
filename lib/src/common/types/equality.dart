import 'list.dart';
import 'map.dart';
import 'ref/value.dart';

/// CEL's equality: lists and maps by what they hold, numbers by value.
bool celEquals(Value a, Value b) {
  if (a is ListValue) {
    if (b is! ListValue || a.value.length != b.value.length) return false;
    for (var i = 0; i < a.value.length; i++) {
      if (!celEquals(a.value[i], b.value[i])) return false;
    }
    return true;
  }
  if (a is MapValue) {
    return b is MapValue &&
        a.value.length == b.value.length &&
        a.value.entries.every((x) => b.value.entries.any(
            (y) => celEquals(x.key, y.key) && celEquals(x.value, y.value)));
  }
  return b is! ListValue && b is! MapValue && a.value == b.value;
}
