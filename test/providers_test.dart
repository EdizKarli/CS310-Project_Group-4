import 'dart:async';

import 'package:cinedeb/models/counter_review.dart';
import 'package:cinedeb/models/movie.dart';
import 'package:cinedeb/models/review.dart';
import 'package:cinedeb/providers/movie_provider.dart';
import 'package:cinedeb/providers/user_reviews_provider.dart';
import 'package:cinedeb/services/movie_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_data.dart';

// Lets the fake streams deliver their data.
Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('MovieProvider', () {
    test('is loading until the movies arrive, then shares them', () async {
      final MovieProvider provider = MovieProvider(
        movieService: FakeMovieService(),
      );
      addTearDown(provider.dispose);
      int notifications = 0;
      provider.addListener(() => notifications++);

      provider.updateUser('u1');
      expect(provider.isLoading, isTrue);

      await settle();
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isFalse);
      expect(
        provider.movies.map((Movie m) => m.title),
        <String>['Inception', 'Parasite', 'Whiplash'],
      );
      expect(provider.movieById('parasite')?.year, 2019);
      expect(provider.movieById('missing'), isNull);
      // Once when loading started and once when the movies arrived.
      expect(notifications, 2);
    });

    test('is empty when there are no movies', () async {
      final MovieProvider provider = MovieProvider(
        movieService: FakeMovieService(movies: <Movie>[]),
      )..updateUser('u1');
      addTearDown(provider.dispose);

      await settle();
      expect(provider.isEmpty, isTrue);
      expect(provider.hasError, isFalse);
    });

    test('shows an error when loading fails and can try again', () async {
      final FakeMovieService service = FakeMovieService(fail: true);
      final MovieProvider provider = MovieProvider(movieService: service)
        ..updateUser('u1');
      addTearDown(provider.dispose);

      await settle();
      expect(provider.hasError, isTrue);
      expect(
        provider.errorMessage,
        'Could not load movies. Please try again later.',
      );
      expect(provider.movies, isEmpty);

      service.fail = false;
      provider.retry();
      await settle();
      expect(provider.hasError, isFalse);
      expect(provider.movies, hasLength(3));
    });

    test('loads once per user and clears the list on logout', () async {
      final FakeMovieService service = FakeMovieService();
      final MovieProvider provider = MovieProvider(movieService: service)
        ..updateUser('u1');
      addTearDown(provider.dispose);
      await settle();

      // Other AuthProvider changes (e.g. isBusy) keep the same user.
      provider.updateUser('u1');
      expect(service.watchCount, 1);

      provider.updateUser(null);
      expect(provider.movies, isEmpty);
      expect(provider.isLoading, isFalse);

      provider.updateUser('u2');
      await settle();
      expect(service.watchCount, 2);
      expect(provider.movies, hasLength(3));
    });
  });

  group('MovieProvider offline', () {
    test('marks saved movies as out of date until new data arrives', () async {
      final StreamController<MovieListUpdate> updates =
          StreamController<MovieListUpdate>();
      addTearDown(updates.close);
      final MovieProvider provider = MovieProvider(
        movieService: FakeMovieService(updates: updates),
      )..updateUser('u1');
      addTearDown(provider.dispose);

      // No connection: Firestore sends the copy saved on the phone.
      final DateTime savedTime = DateTime(2026, 12, 20, 18, 30);
      updates.add(
        MovieListUpdate(
          movies: testMovies,
          fromCache: true,
          lastUpdated: savedTime,
        ),
      );
      await settle();
      expect(provider.movies, hasLength(3));
      expect(provider.mayBeOutdated, isTrue);
      expect(provider.lastUpdated, savedTime);

      // The connection is back and the server sends the list.
      final DateTime newTime = DateTime(2026, 12, 26, 14, 5);
      updates.add(MovieListUpdate(movies: testMovies, lastUpdated: newTime));
      await settle();
      expect(provider.mayBeOutdated, isFalse);
      expect(provider.lastUpdated, newTime);
    });

    test('logging out clears the offline mark', () async {
      final StreamController<MovieListUpdate> updates =
          StreamController<MovieListUpdate>.broadcast();
      addTearDown(updates.close);
      final MovieProvider provider = MovieProvider(
        movieService: FakeMovieService(updates: updates),
      )..updateUser('u1');
      addTearDown(provider.dispose);

      updates.add(MovieListUpdate(movies: testMovies, fromCache: true));
      await settle();
      expect(provider.mayBeOutdated, isTrue);

      provider.updateUser(null);
      expect(provider.mayBeOutdated, isFalse);
      expect(provider.lastUpdated, isNull);
      expect(provider.movies, isEmpty);
    });
  });

  group('UserReviewsProvider', () {
    test("loads only the signed-in user's reviews and counters", () async {
      final UserReviewsProvider provider = UserReviewsProvider(
        reviewService: FakeReviewService(),
      )..updateUser(testUser.uid); // u2
      addTearDown(provider.dispose);
      expect(provider.reviewsLoading, isTrue);
      expect(provider.countersLoading, isTrue);

      await settle();
      expect(provider.reviewsLoading, isFalse);
      expect(provider.countersLoading, isFalse);
      expect(provider.reviews.map((Review r) => r.id), <String>[
        'inception_u2',
      ]);
      expect(provider.counterReviews.map((CounterReview c) => c.id), <String>[
        'c2',
      ]);
      // 8 likes on the review and none on the counter review.
      expect(provider.totalLikes, 8);
      expect(provider.reviewForMovie('inception')?.rating, 4);
      expect(provider.reviewForMovie('parasite'), isNull);
    });

    test('switching users loads the new user and logout clears', () async {
      final UserReviewsProvider provider = UserReviewsProvider(
        reviewService: FakeReviewService(),
      )..updateUser('u2');
      addTearDown(provider.dispose);
      await settle();

      provider.updateUser('u1');
      await settle();
      expect(provider.uid, 'u1');
      expect(provider.reviews.single.id, 'inception_u1');
      expect(provider.counterReviews, isEmpty);
      expect(provider.totalLikes, 12);

      provider.updateUser(null);
      expect(provider.uid, isNull);
      expect(provider.reviews, isEmpty);
      expect(provider.counterReviews, isEmpty);
      expect(provider.reviewsLoading, isFalse);
      expect(provider.countersLoading, isFalse);
    });

    test('shows an error for each list when loading fails', () async {
      final UserReviewsProvider provider = UserReviewsProvider(
        reviewService: FakeReviewService(fail: true),
      )..updateUser('u2');
      addTearDown(provider.dispose);

      await settle();
      expect(provider.reviewsError, 'Could not load your reviews.');
      expect(provider.countersError, 'Could not load your counter reviews.');
      expect(provider.reviews, isEmpty);
    });
  });
}
