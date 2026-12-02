/// Index du dernier élément de [items] (triés par début croissant) dont le
/// début est <= [position], ou -1.
int lastIndexAtOrBefore<T>(
  List<T> items,
  Duration position,
  Duration Function(T item) startOf,
) {
  int lo = 0, hi = items.length - 1, result = -1;
  while (lo <= hi) {
    final mid = (lo + hi) ~/ 2;
    if (startOf(items[mid]) <= position) {
      result = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return result;
}
