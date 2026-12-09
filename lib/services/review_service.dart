import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../models/counter_review.dart';
import '../models/review.dart';

/// Reads reviews and counter-reviews from Firestore and turns them into
/// [Review] / [CounterReview] objects. 
///
/// Every method returns a live stream: the first event holds the current
/// documents, and a new list is sent whenever one of them changes, so every
/// screen updates on its own without a manual refresh.
///
/// Write methods (add, edit, delete, like) are added by the CRUD task (3.2).
class ReviewService {
  ReviewService({FirebaseFirestore? firestore}) : _customDb = firestore;

  /// The service registered with Provider in `main.dart`. Falls back to a new
  /// instance when no provider is found.
  static ReviewService of(BuildContext context) =>
      Provider.of<ReviewService?>(context, listen: false) ?? ReviewService();

  final FirebaseFirestore? _customDb;

  // Looked up on first use, so creating a ReviewService never needs Firebase.
  FirebaseFirestore get _db => _customDb ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _reviews =>
      _db.collection('reviews');

  CollectionReference<Map<String, dynamic>> get _counterReviews =>
      _db.collection('counterReviews');

  /// All reviews of one movie, newest first (Movie Detail, Reviews).
  Stream<List<Review>> watchReviewsForMovie(String movieId) {
    return _watchReviews(() => _reviews.where('movieId', isEqualTo: movieId));
  }

  /// All reviews written by one user, newest first (Profile).
  Stream<List<Review>> watchReviewsByUser(String userId) {
    return _watchReviews(() => _reviews.where('userId', isEqualTo: userId));
  }

  /// The most debated reviews for Home's "Hot Debates" section: reviews with
  /// at least one counter-review, most counter-reviews first.
  Stream<List<Review>> watchHotDebates({int limit = 3}) {
    return _watchReviews(
      () => _reviews
          .where('counterCount', isGreaterThan: 0)
          .orderBy('counterCount', descending: true)
          .limit(limit),
      sort: (Review a, Review b) => b.counterCount.compareTo(a.counterCount),
    );
  }

  /// All counter-reviews written against one review, newest first.
  Stream<List<CounterReview>> watchCounterReviewsFor(String reviewId) {
    return _watchCounterReviews(
      () => _counterReviews.where('reviewId', isEqualTo: reviewId),
    );
  }

  /// All counter-reviews written by one user, newest first (Profile).
  Stream<List<CounterReview>> watchCounterReviewsByUser(String userId) {
    return _watchCounterReviews(
      () => _counterReviews.where('userId', isEqualTo: userId),
    );
  }

  static int _newestReviewFirst(Review a, Review b) =>
      b.createdAt.compareTo(a.createdAt);

  static int _newestCounterFirst(CounterReview a, CounterReview b) =>
      b.createdAt.compareTo(a.createdAt);

  // The query is built inside the stream, so a problem arrives as a stream error
  // instead of crashing the app.
  Stream<List<Review>> _watchReviews(
    Query<Map<String, dynamic>> Function() query, {
    int Function(Review a, Review b) sort = _newestReviewFirst,
  }) async* {
    yield* query().snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) =>
          snapshot.docs
              .map(
                (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                    Review.fromMap(doc.id, doc.data()),
              )
              .toList()
            ..sort(sort),
    );
  }

  Stream<List<CounterReview>> _watchCounterReviews(
    Query<Map<String, dynamic>> Function() query,
  ) async* {
    yield* query().snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) =>
          snapshot.docs
              .map(
                (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                    CounterReview.fromMap(doc.id, doc.data()),
              )
              .toList()
            ..sort(_newestCounterFirst),
    );
  }
}
