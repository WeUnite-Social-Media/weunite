/// Appends [page] to [current], skipping items whose id is already listed.
///
/// The API pages by offset, newest first: when something is published between
/// two loads, every page shifts by one and the next page starts with an item
/// that is already on screen. Keeps the order and the first occurrence.
List<T> appendNewById<T>(
  List<T> current,
  Iterable<T> page,
  Object Function(T item) idOf,
) {
  final seen = {for (final item in current) idOf(item)};
  return [
    ...current,
    for (final item in page)
      if (seen.add(idOf(item))) item,
  ];
}
