import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static const String _homeSortKey = 'home_sort';
  static const String _reviewSortKey = 'review_sort';

  Future<String?> loadHomeSort() => _load(_homeSortKey);

  Future<void> saveHomeSort(String value) => _save(_homeSortKey, value);

  Future<String?> loadReviewSort() => _load(_reviewSortKey);

  Future<void> saveReviewSort(String value) => _save(_reviewSortKey, value);

  Future<String?> _load(String key) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(String key, String value) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {}
  }
}
