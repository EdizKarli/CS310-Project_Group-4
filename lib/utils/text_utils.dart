/// A number with the right word after it, for example "1 Counter Review" and
/// "3 Counter Reviews". [plural] is for words that do not just add an "s".
String countText(int count, String singular, [String? plural]) {
  final String word = count == 1 ? singular : (plural ?? '${singular}s');
  return '$count $word';
}
