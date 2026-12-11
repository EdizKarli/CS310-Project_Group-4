import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/counter_review.dart';
import '../models/review.dart';
import '../services/review_service.dart';

/// The signed-in user's own reviews and counter-reviews, shared by every
/// screen that needs them (Profile and its stats, for now).
///
/// Both lists listen to Firestore, so a review written or deleted on one
/// screen shows up in the other screens right away.
///
/// It is created in `main.dart` with a ChangeNotifierProxyProvider, which
/// calls [updateUser] whenever the signed-in user changes. After logout the
/// lists are cleared, so the next user never sees the previous user's data.
class UserReviewsProvider extends ChangeNotifier {
  UserReviewsProvider({ReviewService? reviewService})
      : _service = reviewService ?? ReviewService();

  final ReviewService _service;
  StreamSubscription<List<Review>>? _reviewsSubscription;
  StreamSubscription<List<CounterReview>>? _countersSubscription;
  bool _disposed = false;

  bool _hasUserInfo = false;
  String? _uid;

  List<Review> _reviews = const <Review>[];
  bool _reviewsLoading = true;
  String? _reviewsError;

  List<CounterReview> _counters = const <CounterReview>[];
  bool _countersLoading = true;
  String? _countersError;

  /// uid of the user whose data is loaded, or null when signed out.
  String? get uid => _uid;

  /// The user's reviews, newest first.
  List<Review> get reviews => _reviews;
  bool get reviewsLoading => _reviewsLoading;
  String? get reviewsError => _reviewsError;

  /// The user's counter-reviews, newest first.
  List<CounterReview> get counterReviews => _counters;
  bool get countersLoading => _countersLoading;
  String? get countersError => _countersError;

  /// Likes on all of the user's reviews and counter-reviews together.
  int get totalLikes {
    int total = 0;
    for (final Review review in _reviews) {
      total += review.likes;
    }
    for (final CounterReview counter in _counters) {
      total += counter.likes;
    }
    return total;
  }

  /// The user's review of the movie with [movieId], or null if there is none.
  Review? reviewForMovie(String movieId) {
    for (final Review review in _reviews) {
      if (review.movieId == movieId) return review;
    }
    return null;
  }

  /// Loads the lists of the signed-in user [uid], or clears them when [uid]
  /// is null (signed out).
  void updateUser(String? uid) {
    if (_hasUserInfo && uid == _uid) return;
    _hasUserInfo = true;
    _uid = uid;
    _listen();
  }

  /// Loads both lists again, for example after an error.
  void retry() {
    if (_uid != null) _listen();
  }

  void _listen() {
    _cancel();
    _reviews = const <Review>[];
    _counters = const <CounterReview>[];
    _reviewsError = null;
    _countersError = null;

    final String? uid = _uid;
    if (uid == null) {
      _reviewsLoading = false;
      _countersLoading = false;
      _notify();
      return;
    }

    _reviewsLoading = true;
    _countersLoading = true;
    _notify();

    _reviewsSubscription = _service.watchReviewsByUser(uid).listen(
      (List<Review> reviews) {
        _reviews = List<Review>.unmodifiable(reviews);
        _reviewsLoading = false;
        _reviewsError = null;
        _notify();
      },
      onError: (Object error) {
        _reviewsLoading = false;
        _reviewsError = 'Could not load your reviews.';
        _notify();
      },
    );

    _countersSubscription = _service.watchCounterReviewsByUser(uid).listen(
      (List<CounterReview> counters) {
        _counters = List<CounterReview>.unmodifiable(counters);
        _countersLoading = false;
        _countersError = null;
        _notify();
      },
      onError: (Object error) {
        _countersLoading = false;
        _countersError = 'Could not load your counter reviews.';
        _notify();
      },
    );
  }

  void _cancel() {
    _reviewsSubscription?.cancel();
    _reviewsSubscription = null;
    _countersSubscription?.cancel();
    _countersSubscription = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancel();
    super.dispose();
  }
}
