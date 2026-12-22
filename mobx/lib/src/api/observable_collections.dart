import 'dart:collection';
import 'dart:math';

import 'package:meta/meta.dart';
import 'package:mobx/mobx.dart';

part 'observable_collections/observable_list.dart';
part 'observable_collections/observable_map.dart';
part 'observable_collections/observable_queue.dart';
part 'observable_collections/observable_set.dart';

/// Names the atom that tracks one element or key of the collection [owner].
///
/// The atom is created on the first read of that member inside a derivation,
/// so an arbitrary `toString` would run there: it can be expensive, and every
/// observable it reads would become a dependency of the derivation. Only
/// members whose string form is cheap and reads nothing are spelled out.
String _memberAtomName(String owner, Object? member) {
  if (member == null || member is bool || member is num || member is String) {
    return '$owner[$member]';
  }
  if (member is Enum) {
    return '$owner[${member.runtimeType}.${member.name}]';
  }
  final hash = identityHashCode(member).toRadixString(16);
  return '$owner[${member.runtimeType}#$hash]';
}
