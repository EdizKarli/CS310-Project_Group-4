import 'dart:async';

import 'package:cinedeb/models/movie.dart';
import 'package:cinedeb/models/review.dart';
import 'package:cinedeb/screens/home_screen.dart';
import 'package:cinedeb/screens/profile_screen.dart';
import 'package:cinedeb/services/movie_service.dart';
import 'package:cinedeb/utils/app_theme.dart';
import 'package:cinedeb/widgets/movie_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_data.dart';

void main() {
  Widget buildTestApp({FakeReviewService? reviewService}) {
    return withProviders(
      MaterialApp(
        theme: AppTheme.dark,
        home: const HomeScreen(),
      ),
      reviewService: reviewService,
      signedInAs: testUser,
    );
  }

  // Builds the screen and lets the movie and review streams deliver data.
  Future<void> pumpHome(
    WidgetTester tester, {
    FakeReviewService? service,
  }) async {
    await tester.pumpWidget(buildTestApp(reviewService: service));
    await tester.pump();
  }

  void setScreenSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  // The outer vertical list of the Home screen.
  final Finder homeList = find.byType(Scrollable).first;

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 200, scrollable: homeList);
    await tester.pumpAndSettle();
  }

  String firstMovieCardTitle(WidgetTester tester) {
    return tester
        .widgetList<MovieListCard>(find.byType(MovieListCard))
        .first
        .movie
        .title;
  }

  testWidgets('HomeScreen renders greeting, search, tiles and sections', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpHome(tester);

    expect(find.text('CINEDEB'), findsOneWidget);
    expect(find.text('WELCOME BACK, @CINEDEB_USER'), findsOneWidget);
    expect(find.text('What are we debating today?'), findsOneWidget);
    expect(find.text('Search by title, year or rating'), findsOneWidget);
    expect(find.text('GO'), findsOneWidget);
    expect(find.text('Top rated'), findsOneWidget);
    expect(find.text('New releases'), findsOneWidget);
    expect(find.text('My reviews'), findsOneWidget);
    expect(find.text('My counters'), findsOneWidget);
    expect(find.text('TRENDING NOW'), findsOneWidget);
    expect(find.byType(TrendingMovieTile), findsWidgets);

    await scrollTo(tester, find.text('HOT DEBATES'));
    expect(find.text('HOT DEBATES'), findsOneWidget);

    await scrollTo(tester, find.text('ALL MOVIES'));
    expect(find.text('Sort: Popular'), findsOneWidget);
  });

  testWidgets('Hot Debates shows the most debated reviews from the service', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpHome(tester);

    // inception_u1 has 5 counters, inception_u2 has 2, inception_u3 has none.
    await scrollTo(tester, find.text('5 Counter Reviews'));
    expect(find.text('5 Counter Reviews'), findsOneWidget);
    await scrollTo(tester, find.text('2 Counter Reviews'));
    expect(find.text('2 Counter Reviews'), findsOneWidget);
    expect(find.text('0 Counter Reviews'), findsNothing);
  });

  testWidgets('Hot Debates shows a message when there are no debates', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpHome(tester, service: FakeReviewService(reviews: <Review>[]));

    await scrollTo(
      tester,
      find.text('No debates yet. Challenge a review to start one!'),
    );
    expect(
      find.text('No debates yet. Challenge a review to start one!'),
      findsOneWidget,
    );
  });

  testWidgets('Hot Debates shows an error when loading fails', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpHome(tester, service: FakeReviewService(fail: true));

    await scrollTo(tester, find.text('Could not load debates.'));
    expect(find.text('Could not load debates.'), findsOneWidget);
  });

  testWidgets('Shows a message when there are no movies', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await tester.pumpWidget(
      withProviders(
        MaterialApp(theme: AppTheme.dark, home: const HomeScreen()),
        movieService: FakeMovieService(movies: <Movie>[]),
        signedInAs: testUser,
      ),
    );
    await tester.pump();

    expect(find.text('No movies yet.'), findsOneWidget);
    expect(find.byType(TrendingMovieTile), findsNothing);
    expect(find.byType(MovieListCard), findsNothing);
  });

  testWidgets('Shows an error when the movies cannot be loaded', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await tester.pumpWidget(
      withProviders(
        MaterialApp(theme: AppTheme.dark, home: const HomeScreen()),
        movieService: FakeMovieService(fail: true),
        signedInAs: testUser,
      ),
    );
    await tester.pump();

    expect(
      find.text('Could not load movies. Please try again later.'),
      findsOneWidget,
    );
    expect(find.byType(MovieListCard), findsNothing);
  });

  testWidgets('Offline banner shows for saved movies and hides when online', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    final StreamController<MovieListUpdate> updates =
        StreamController<MovieListUpdate>.broadcast();
    addTearDown(updates.close);
    await tester.pumpWidget(
      withProviders(
        MaterialApp(theme: AppTheme.dark, home: const HomeScreen()),
        movieService: FakeMovieService(updates: updates),
        signedInAs: testUser,
      ),
    );

    // No connection: the movies saved on the phone are shown with the banner.
    updates.add(
      MovieListUpdate(
        movies: testMovies,
        fromCache: true,
        lastUpdated: DateTime(2026, 12, 26, 9, 5),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(OfflineBanner), findsOneWidget);
    expect(
      find.text(
        'You are offline. Showing saved movies. Last updated 26/12 at 09:05.',
      ),
      findsOneWidget,
    );
    expect(find.byType(TrendingMovieTile), findsWidgets);

    // Back online: fresh data arrives and the banner goes away.
    updates.add(MovieListUpdate(movies: testMovies));
    await tester.pumpAndSettle();
    expect(find.byType(OfflineBanner), findsNothing);
    expect(find.byType(TrendingMovieTile), findsWidgets);
  });

  testWidgets('Offline with no saved movies shows Retry, not "No movies yet"', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    final StreamController<MovieListUpdate> updates =
        StreamController<MovieListUpdate>.broadcast();
    addTearDown(updates.close);
    final FakeMovieService service = FakeMovieService(updates: updates);
    await tester.pumpWidget(
      withProviders(
        MaterialApp(theme: AppTheme.dark, home: const HomeScreen()),
        movieService: service,
        signedInAs: testUser,
      ),
    );

    updates.add(const MovieListUpdate(movies: <Movie>[], fromCache: true));
    await tester.pumpAndSettle();
    expect(
      find.text('You are offline and no movies are saved on this phone yet.'),
      findsOneWidget,
    );
    expect(find.text('No movies yet.'), findsNothing);
    expect(find.byType(OfflineBanner), findsNothing);

    // Retry loads the movies again.
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(service.watchCount, 2);
  });

  testWidgets('Sort sheet changes the order of All Movies', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpHome(tester);

    await scrollTo(tester, find.text('Sort: Popular'));
    // Most reviewed movie comes first by default.
    expect(firstMovieCardTitle(tester), 'Inception');

    await tester.tap(find.text('Sort: Popular'));
    await tester.pumpAndSettle();
    expect(find.text('Sort movies'), findsOneWidget);

    await tester.tap(find.text('Highest rating'));
    await tester.pumpAndSettle();
    expect(find.text('Sort movies'), findsNothing);
    expect(find.text('Sort: Highest rating'), findsOneWidget);
    expect(firstMovieCardTitle(tester), 'Parasite');
  });

  testWidgets('My counters opens Profile on the counters tab', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpHome(tester);

    await tester.tap(find.text('My counters'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    // username02's counter-review on username01's review.
    expect(find.textContaining("On username01's review"), findsOneWidget);

    // Home in the bottom bar returns to the Home screen.
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('What are we debating today?'), findsOneWidget);
  });

  testWidgets('Hot debate opens Counter Reviews and Home tab comes back', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpHome(tester);

    await scrollTo(tester, find.text('5 Counter Reviews'));
    await tester.tap(find.text('5 Counter Reviews'));
    await tester.pumpAndSettle();
    expect(find.text('Counter Reviews'), findsOneWidget);
    expect(find.text("on username01's review"), findsOneWidget);
    // The two counter-reviews in the test data.
    expect(find.text('2 Counter Reviews'), findsOneWidget);
    expect(find.text('debater01'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Counter Reviews'), findsNothing);
  });

  testWidgets('Tapping a hot debate card opens the Reviews screen', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    await pumpHome(tester);

    await scrollTo(tester, find.text('INCEPTION').first);
    await tester.tap(find.text('INCEPTION').first);
    await tester.pumpAndSettle();
    expect(find.text('Reviews'), findsOneWidget);
    expect(find.text('Inception'), findsOneWidget);
  });

  testWidgets('Scrolling to the bottom and back to the top does not crash', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester, const Size(412, 915));
    // Ten movies, so Hot Debates goes far off screen at the bottom.
    final List<Movie> manyMovies = <Movie>[
      for (int i = 0; i < 10; i++)
        Movie.fromMap('movie-$i', <String, dynamic>{
          'title': 'Movie $i',
          'year': 2000 + i,
        }),
    ];
    await tester.pumpWidget(
      withProviders(
        MaterialApp(theme: AppTheme.dark, home: const HomeScreen()),
        movieService: FakeMovieService(movies: manyMovies),
        signedInAs: testUser,
      ),
    );
    await tester.pump();

    await tester.fling(homeList, const Offset(0, -5000), 3000);
    await tester.pumpAndSettle();
    expect(find.text('HOT DEBATES'), findsNothing);

    await tester.fling(homeList, const Offset(0, 5000), 3000);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('What are we debating today?'), findsOneWidget);

    await scrollTo(tester, find.text('5 Counter Reviews'));
    expect(find.text('5 Counter Reviews'), findsOneWidget);
  });

  // Small, medium and large phones in portrait mode.
  const List<Size> phoneSizes = <Size>[
    Size(320, 568),
    Size(360, 640),
    Size(430, 932),
  ];

  for (final Size size in phoneSizes) {
    testWidgets('HomeScreen has no overflow on a ${size.width.toInt()}x'
        '${size.height.toInt()} screen', (WidgetTester tester) async {
      setScreenSize(tester, size);
      await pumpHome(tester);

      // Scroll the Trending row to its end.
      await tester.drag(
        find.byType(TrendingMovieTile).first,
        const Offset(-1000, 0),
      );
      await tester.pumpAndSettle();

      // Scroll down to the last movie in the list.
      await scrollTo(tester, find.text('Whiplash'));
      expect(find.text('Whiplash'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
