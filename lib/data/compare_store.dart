import 'package:flutter/foundation.dart';

/// Selección actual de propiedades para comparar (máximo 3).
class CompareStore {
  CompareStore._();
  static const max = 3;
  static final ids = ValueNotifier<List<int>>([]);

  static bool contains(int id) => ids.value.contains(id);

  /// Devuelve false si ya hay [max] propiedades seleccionadas.
  static bool toggle(int id) {
    final list = [...ids.value];
    if (list.contains(id)) {
      list.remove(id);
    } else {
      if (list.length >= max) return false;
      list.add(id);
    }
    ids.value = list;
    return true;
  }

  static void remove(int id) => ids.value = ids.value.where((e) => e != id).toList();
  static void set(List<int> list) => ids.value = list.take(max).toList();
  static void clear() => ids.value = [];
}
