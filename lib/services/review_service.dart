import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../models/counter_review.dart';
import '../models/review.dart';

class ReviewServiceException implements Exception {
  const ReviewServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads reviews and counter-reviews from Firestore and turns them into
/// [Review] / [CounterReview] objects. 
///
/// Every method returns a live stream: the first event holds the current
/// documents, and a new list is sent whenever one of them changes, so every
/// screen updates on its own without a manual refresh.
class ReviewService {
  ReviewService({
    FirebaseFirestore? firestore,
    this.writeTimeout = const Duration(seconds: 5),
    this.queuedWriteTimeout = const Duration(milliseconds: 1500),
  }) : _customDb = firestore;

  /// The service registered with Provider in `main.dart`. Falls back to a new
  /// instance when no provider is found.
  static ReviewService of(BuildContext context) =>
      Provider.of<ReviewService?>(context, listen: false) ?? ReviewService();

  static const String offlineMessage =
      'You are offline. Please check your connection and try again.';
  static const String queuedOfflineMessage =
      'Will be sent when you are back online';

  final FirebaseFirestore? _customDb;
  final Duration writeTimeout;
  final Duration queuedWriteTimeout;

  bool _lastWriteQueued = false;

  /// True if the most recent queued write timed out waiting for the server and
  /// will sync automatically when connectivity returns.
  bool get lastWriteQueued => _lastWriteQueued;

  // Looked up on first use, so creating a ReviewService never needs Firebase.
  FirebaseFirestore get _db => _customDb ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _reviews =>
      _db.collection('reviews');

  CollectionReference<Map<String, dynamic>> get _counterReviews =>
      _db.collection('counterReviews');

  CollectionReference<Map<String, dynamic>> get _movies =>
      _db.collection('movies');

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

  Stream<Review?> watchReview(String reviewId) async* {
    yield* _reviews.doc(reviewId).snapshots().map(
      (DocumentSnapshot<Map<String, dynamic>> doc) {
        final Map<String, dynamic>? data = doc.data();
        return data == null ? null : Review.fromMap(doc.id, data);
      },
    );
  }

  Future<void> saveReview(Review review) {
    return runTransactionalWrite(
      'Could not save your review. Please try again.',
      () {
        return _db.runTransaction<void>((Transaction tx) async {
          final DocumentReference<Map<String, dynamic>> reviewRef =
              _reviews.doc(review.id);
          final DocumentReference<Map<String, dynamic>> movieRef =
              _movies.doc(review.movieId);
          final DocumentSnapshot<Map<String, dynamic>> existing =
              await tx.get(reviewRef);
          final Map<String, dynamic>? oldData = existing.data();

          if (oldData == null) {
            tx.set(reviewRef, review.toMap());
            tx.update(movieRef, <String, dynamic>{
              'reviewCount': FieldValue.increment(1),
              'ratingTotal': FieldValue.increment(review.rating),
            });
            return;
          }

          final Review oldReview = Review.fromMap(existing.id, oldData);
          tx.update(reviewRef, <String, dynamic>{
            'rating': review.rating,
            'text': review.text,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          tx.update(movieRef, <String, dynamic>{
            'ratingTotal':
                FieldValue.increment(review.rating - oldReview.rating),
          });
        });
      },
    );
  }

  Future<void> deleteReview(Review review) {
    return runTransactionalWrite(
      'Could not delete your review. Please try again.',
      () {
        return _db.runTransaction<void>((Transaction tx) async {
          final DocumentReference<Map<String, dynamic>> reviewRef =
              _reviews.doc(review.id);
          final DocumentSnapshot<Map<String, dynamic>> existing =
              await tx.get(reviewRef);
          final Map<String, dynamic>? data = existing.data();
          if (data == null) return;

          final Review stored = Review.fromMap(existing.id, data);
          tx.delete(reviewRef);
          tx.update(_movies.doc(stored.movieId), <String, dynamic>{
            'reviewCount': FieldValue.increment(-1),
            'ratingTotal': FieldValue.increment(-stored.rating),
          });
        });
      },
    );
  }

  Future<void> toggleReviewLike(Review review, String uid) {
    return _toggleReaction(
      _reviews.doc(review.id),
      uid,
      field: 'likedBy',
      otherField: 'dislikedBy',
      isOn: review.isLikedBy(uid),
    );
  }

  Future<void> toggleReviewDislike(Review review, String uid) {
    return _toggleReaction(
      _reviews.doc(review.id),
      uid,
      field: 'dislikedBy',
      otherField: 'likedBy',
      isOn: review.isDislikedBy(uid),
    );
  }

  Future<void> addCounterReview(CounterReview counter) {
    return runQueuedWrite(
      'Could not post your counter review. Please try again.',
      () {
        final WriteBatch batch = _db.batch();
        batch.set(_counterReviews.doc(), counter.toMap());
        batch.update(_reviews.doc(counter.reviewId), <String, dynamic>{
          'counterCount': FieldValue.increment(1),
        });
        batch.update(_movies.doc(counter.movieId), <String, dynamic>{
          'debateCount': FieldValue.increment(1),
        });
        return batch.commit();
      },
    );
  }

  Future<void> deleteCounterReview(CounterReview counter) {
    return runTransactionalWrite(
      'Could not delete your counter review. Please try again.',
      () {
        return _db.runTransaction<void>((Transaction tx) async {
          final DocumentReference<Map<String, dynamic>> reviewRef =
              _reviews.doc(counter.reviewId);
          final DocumentSnapshot<Map<String, dynamic>> review =
              await tx.get(reviewRef);

          tx.delete(_counterReviews.doc(counter.id));
          if (review.exists) {
            tx.update(reviewRef, <String, dynamic>{
              'counterCount': FieldValue.increment(-1),
            });
          }
          tx.update(_movies.doc(counter.movieId), <String, dynamic>{
            'debateCount': FieldValue.increment(-1),
          });
        });
      },
    );
  }

  Future<void> toggleCounterLike(CounterReview counter, String uid) {
    return _toggleReaction(
      _counterReviews.doc(counter.id),
      uid,
      field: 'likedBy',
      otherField: 'dislikedBy',
      isOn: counter.isLikedBy(uid),
    );
  }

  Future<void> toggleCounterDislike(CounterReview counter, String uid) {
    return _toggleReaction(
      _counterReviews.doc(counter.id),
      uid,
      field: 'dislikedBy',
      otherField: 'likedBy',
      isOn: counter.isDislikedBy(uid),
    );
  }

  Future<void> _toggleReaction(
    DocumentReference<Map<String, dynamic>> ref,
    String uid, {
    required String field,
    required String otherField,
    required bool isOn,
  }) {
    return runQueuedWrite('Could not save your reaction. Please try again.', () {
      return ref.update(
        isOn
            ? <String, dynamic>{field: FieldValue.arrayRemove(<String>[uid])}
            : <String, dynamic>{
                field: FieldValue.arrayUnion(<String>[uid]),
                otherField: FieldValue.arrayRemove(<String>[uid]),
              },
      );
    });
  }

  /// Runs a Firestore transaction with a short timeout so saving or deleting
  /// does not hang indefinitely when the device is offline.
  @visibleForTesting
  Future<void> runTransactionalWrite(
    String errorMessage,
    Future<void> Function() action,
  ) async {
    _lastWriteQueued = false;
    try {
      await action().timeout(writeTimeout);
    } on TimeoutException {
      throw const ReviewServiceException(offlineMessage);
    } on FirebaseException catch (e) {
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        throw const ReviewServiceException(offlineMessage);
      }
      throw ReviewServiceException(errorMessage);
    } catch (_) {
      throw ReviewServiceException(errorMessage);
    }
  }

  /// Runs a Firestore write that queues locally offline (batch or update).
  /// When waiting for the server times out, marks [lastWriteQueued] so the UI
  /// informs the user instead of asking them to retry and create duplicates.
  @visibleForTesting
  Future<void> runQueuedWrite(
    String errorMessage,
    Future<void> Function() action,
  ) async {
    _lastWriteQueued = false;
    try {
      await action().timeout(queuedWriteTimeout);
    } on TimeoutException {
      _lastWriteQueued = true;
    } on FirebaseException catch (e) {
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        _lastWriteQueued = true;
        return;
      }
      throw ReviewServiceException(errorMessage);
    } catch (_) {
      throw ReviewServiceException(errorMessage);
    }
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
