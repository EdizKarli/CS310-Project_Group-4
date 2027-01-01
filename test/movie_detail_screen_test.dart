import 'package:cinedeb/models/movie.dart';
import 'package:cinedeb/models/review.dart';
import 'package:cinedeb/screens/movie_detail_screen.dart';
import 'package:cinedeb/screens/reviews_screen.dart';
import 'package:cinedeb/screens/write_review_screen.dart';
import 'package:cinedeb/utils/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_data.dart';

void main() {
  // Inception: 2010, Sci-Fi · Action. Its three test reviews have ratings
  // 8, 4 and 7 and 5 + 2 + 0 counter-reviews.
  final Movie movie = testMovies.first;

  // Signed in as username02 (u2), who wrote one of the three reviews.
  Future<void> pumpDetail(
    WidgetTester tester, {
    FakeReviewService? service,
  }) async {
    await tester.pumpWidget(
      withProviders(
        MaterialApp(
          theme: AppTheme.dark,
          home: MovieDetailScreen(movie: movie),
        ),
        reviewService: service,
        signedInAs: testUser,
      ),
    );
    await tester.pump(); // let the reviews stream deliver its data
  }

  void setScreenSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('MovieDetailScreen shows the movie info and summary', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpDetail(tester);

    expect(find.text('Movie Details'), findsOneWidget);
    expect(find.text('Inception'), findsWidgets); // app bar and header
    expect(find.text('RELEASED 2010'), findsOneWidget);
    expect(find.text('Sci-Fi'), findsOneWidget);
    expect(find.text('Action'), findsOneWidget);
    expect(find.text('SUMMARY'), findsOneWidget);
    expect(find.textContaining('plant one'), findsOneWidget);
    // username02 already reviewed Inception, so the button edits that review.
    expect(find.text('Edit Your Review'), findsOneWidget);
  });

  testWidgets('Header counts come from the loaded reviews', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpDetail(tester);

    expect(find.text('3 REVIEWS · 7 DEBATES'), findsOneWidget);
    await scrollTo(tester, find.text('See all (3)'));
    expect(find.text('See all (3)'), findsOneWidget);
  });

  testWidgets('Own review comes first, then the most liked ones', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpDetail(tester);

    await scrollTo(tester, find.text('TOP REVIEWS'));
    final List<String> authors = tester
        .widgetList<Text>(find.textContaining(RegExp(r'^username0\d$')))
        .map((Text t) => t.data!)
        .toList();
    expect(authors, <String>['username02', 'username01', 'username03']);

    await scrollTo(tester, find.text('Like 12'));
    expect(find.text('5 Counter Reviews'), findsOneWidget);

    // Only the signed-in user's own review has a Delete button.
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('Shows a message when the movie has no reviews', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpDetail(tester, service: FakeReviewService(reviews: <Review>[]));

    await scrollTo(
      tester,
      find.text('No reviews yet. Be the first to write one!'),
    );
    expect(
      find.text('No reviews yet. Be the first to write one!'),
      findsOneWidget,
    );
    expect(find.text('0 REVIEWS · 0 DEBATES'), findsOneWidget);
  });

  testWidgets('Shows an error message when reviews cannot be loaded', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpDetail(tester, service: FakeReviewService(fail: true));

    await scrollTo(tester, find.text('Could not load reviews.'));
    expect(find.text('Could not load reviews.'), findsOneWidget);
    // The header falls back to the counts stored on the movie.
    expect(find.text('124 REVIEWS · 38 DEBATES'), findsOneWidget);
  });

  testWidgets('See all opens the Reviews screen with every review', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpDetail(tester);

    await scrollTo(tester, find.text('See all (3)'));
    await tester.tap(find.text('See all (3)'));
    await tester.pumpAndSettle();

    expect(find.byType(ReviewsScreen), findsOneWidget);
    expect(find.text('Reviews'), findsOneWidget);
    expect(find.text('username03'), findsOneWidget);
  });

  testWidgets('Write a Review opens an empty form', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    // Without username02's review, so they have not reviewed Inception yet.
    await pumpDetail(
      tester,
      service: FakeReviewService(
        reviews: testReviews.where((Review r) => r.userId != 'u2').toList(),
      ),
    );

    await tester.tap(find.text('Write a Review'));
    await tester.pumpAndSettle();
    expect(find.byType(WriteReviewScreen), findsOneWidget);
    expect(find.text('Post Review'), findsOneWidget);
    expect(find.text('Tap a number to rate the movie.'), findsOneWidget);
  });

  testWidgets('Edit Your Review opens the form filled in', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpDetail(tester);

    await tester.tap(find.text('Edit Your Review'));
    await tester.pumpAndSettle();
    expect(find.byType(WriteReviewScreen), findsOneWidget);
    expect(find.text('Selected: 4/10 · Bad'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);
  });

  testWidgets('Like is saved with the review service', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    final FakeReviewService service = FakeReviewService();
    await pumpDetail(tester, service: service);

    await scrollTo(tester, find.text('Like 12'));
    await tester.tap(find.text('Like 12'));
    await tester.pumpAndSettle();
    expect(service.writes, <String>['like inception_u1']);
  });

  testWidgets('Delete asks first, then deletes the own review', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    final FakeReviewService service = FakeReviewService();
    await pumpDetail(tester, service: service);

    await scrollTo(tester, find.text('Delete'));
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this review?'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete'),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.writes, <String>['delete inception_u2']);
    expect(find.text('Review deleted'), findsOneWidget);
  });

  testWidgets('Shows an error when a like cannot be saved', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    final FakeReviewService service = FakeReviewService()..failWrites = true;
    await pumpDetail(tester, service: service);

    await scrollTo(tester, find.text('Like 12'));
    await tester.tap(find.text('Like 12'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save. Please try again.'), findsOneWidget);
  });

  // Small, medium and large phones in portrait mode.
  const List<Size> phoneSizes = <Size>[
    Size(320, 568),
    Size(360, 640),
    Size(430, 932),
  ];

  for (final Size size in phoneSizes) {
    testWidgets('MovieDetailScreen has no overflow on a ${size.width.toInt()}x'
        '${size.height.toInt()} screen', (WidgetTester tester) async {
      setScreenSize(tester, size);
      await pumpDetail(tester);

      await scrollTo(tester, find.text('username03'));
      expect(find.text('username03'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
