import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/review.dart';

/// A review the user started writing but has not posted yet.
class ReviewDraft {
  const ReviewDraft({this.rating, this.text = ''});

  /// Rating from 1 to 10, or null if none was picked yet.
  final int? rating;
  final String text;

  bool get isEmpty => rating == null && text.trim().isEmpty;
}

/// Saves unfinished reviews on the phone with Shared Preferences, so they are
/// still there after the app is closed.
///
/// Each user has a separate draft for each movie, so accounts sharing a phone
/// never see each other's drafts.
class DraftService {
  /// Saves [draft], replacing the older one. An empty draft is deleted.
  Future<void> saveDraft({
    required String userId,
    required String movieId,
    required ReviewDraft draft,
  }) async {
    if (draft.isEmpty) {
      await deleteDraft(userId: userId, movieId: movieId);
      return;
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key(userId, movieId),
        jsonEncode(<String, dynamic>{
          'rating': draft.rating,
          'text': draft.text,
        }),
      );
    } catch (_) {}
  }

  /// The saved draft, or null if there is none or it cannot be read.
  Future<ReviewDraft?> loadDraft({
    required String userId,
    required String movieId,
  }) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? saved = prefs.getString(_key(userId, movieId));
      if (saved == null) return null;

      final Object? data = jsonDecode(saved);
      if (data is! Map<String, dynamic>) return null;

      final Object? rating = data['rating'];
      final Object? text = data['text'];
      final ReviewDraft draft = ReviewDraft(
        rating: rating is int &&
                rating >= Review.minRating &&
                rating <= Review.maxRating
            ? rating
            : null,
        text: text is String ? text : '',
      );
      return draft.isEmpty ? null : draft;
    } catch (_) {
      return null;
    }
  }

  Future<void> deleteDraft({
    required String userId,
    required String movieId,
  }) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(userId, movieId));
    } catch (_) {}
  }

  String _key(String userId, String movieId) =>
      'review_draft_${Review.docIdFor(movieId: movieId, userId: userId)}';
}
