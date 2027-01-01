import 'package:cinedeb/models/movie.dart';
import 'package:cinedeb/screens/home_screen.dart';
import 'package:cinedeb/screens/search_results_screen.dart';
import 'package:cinedeb/utils/app_theme.dart';
import 'package:cinedeb/widgets/movie_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_data.dart';

void main() {
  // The movies come from the shared MovieProvider, which withProviders fills
  // with the test movies (or with [movieService], to test other states).
  Widget buildTestApp(Widget home, {FakeMovieService? movieService}) {
    return withProviders(
      MaterialApp(theme: AppTheme.dark, home: home),
      movieService: movieService,
    );
  }

  // Home with the test movies, after its streams have delivered their data.
  Future<void> pumpHome(WidgetTester tester) async {
    await tester.pumpWidget(buildTestApp(const HomeScreen()));
    await tester.pump();
  }

  void setScreenSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  // The vertical results list (the search field scrolls horizontally).
  final Finder resultsList = find
      .byWidgetPredicate(
        (Widget w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .first;

  String firstResultTitle(WidgetTester tester) {
    return tester
        .widgetList<MovieListCard>(find.byType(MovieListCard))
        .first
        .movie
        .title;
  }

  Future<void> pickOption(
    WidgetTester tester,
    String chipLabel,
    String option,
  ) async {
    await tester.tap(find.text(chipLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option));
    await tester.pumpAndSettle();
  }

  group('Search query', () {
    testWidgets('shows the matching movies for the initial query', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await tester.pumpWidget(
        buildTestApp(
          const SearchResultsScreen(initialQuery: 'parasite'),
        ),
      );

      expect(find.text('FILTERS'), findsOneWidget);
      expect(find.text('1 RESULT FOR "PARASITE"'), findsOneWidget);
      expect(find.byType(MovieListCard), findsOneWidget);
      expect(firstResultTitle(tester), 'Parasite');
      expect(find.text('END OF RESULTS'), findsOneWidget);
    });

    testWidgets('typing updates the results and clear resets them', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await tester.pumpWidget(
        buildTestApp(const SearchResultsScreen()),
      );
      expect(find.text('3 MOVIES'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'whip');
      await tester.pump();
      expect(find.text('1 RESULT FOR "WHIP"'), findsOneWidget);
      expect(firstResultTitle(tester), 'Whiplash');

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(find.text('3 MOVIES'), findsOneWidget);
      expect(find.byTooltip('Clear search'), findsNothing);
    });

    testWidgets('matches by year, by rating and by genre', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await tester.pumpWidget(
        buildTestApp(const SearchResultsScreen()),
      );

      await tester.enterText(find.byType(TextField), '2014');
      await tester.pump();
      expect(find.text('1 RESULT FOR "2014"'), findsOneWidget);

      // A number up to 10 means "rated at least this".
      await tester.enterText(find.byType(TextField), '8.5');
      await tester.pump();
      expect(find.text('2 RESULTS FOR "8.5"'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'drama');
      await tester.pump();
      expect(find.text('2 RESULTS FOR "DRAMA"'), findsOneWidget);
    });

    testWidgets('shows an empty state when nothing matches', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await tester.pumpWidget(
        buildTestApp(
          const SearchResultsScreen(initialQuery: 'zzz'),
        ),
      );

      expect(find.text('0 RESULTS FOR "ZZZ"'), findsOneWidget);
      expect(find.text('No movies found'), findsOneWidget);
      expect(find.byType(MovieListCard), findsNothing);
      expect(find.text('END OF RESULTS'), findsNothing);
    });
  });

  group('Loading, empty and error states', () {
    testWidgets('shows a spinner while the movies are loading', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await tester.pumpWidget(
        buildTestApp(
          const SearchResultsScreen(),
          movieService: FakeMovieService(neverLoads: true),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(MovieListCard), findsNothing);
      expect(find.text('FILTERS'), findsOneWidget);
    });

    testWidgets('shows a message when there are no movies', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await tester.pumpWidget(
        buildTestApp(
          const SearchResultsScreen(),
          movieService: FakeMovieService(movies: <Movie>[]),
        ),
      );

      expect(find.text('No movies yet.'), findsOneWidget);
      expect(find.byType(MovieListCard), findsNothing);
    });

    testWidgets('shows an error when the movies cannot be loaded', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await tester.pumpWidget(
        buildTestApp(
          const SearchResultsScreen(),
          movieService: FakeMovieService(fail: true),
        ),
      );

      expect(
        find.text('Could not load movies. Please try again later.'),
        findsOneWidget,
      );
      expect(find.byType(MovieListCard), findsNothing);
    });
  });

  group('Filters and sort', () {
    testWidgets('rating and genre filters combine and can be cleared', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await tester.pumpWidget(
        buildTestApp(const SearchResultsScreen()),
      );
      expect(find.text('Clear filters'), findsNothing);

      await pickOption(tester, 'Rating: Any', '8.5+');
      expect(find.text('Rating: 8.5+'), findsOneWidget);
      expect(find.text('2 MOVIES'), findsOneWidget);

      await pickOption(tester, 'Genre: Any', 'Music');
      expect(find.text('Genre: Music'), findsOneWidget);
      expect(find.text('1 MOVIE'), findsOneWidget);

      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Rating: Any'), findsOneWidget);
      expect(find.text('Genre: Any'), findsOneWidget);
      expect(find.text('3 MOVIES'), findsOneWidget);
    });

    testWidgets('year filter keeps only movies from that period', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await tester.pumpWidget(
        buildTestApp(const SearchResultsScreen()),
      );

      await pickOption(tester, 'Year: Any', 'Before 2000');
      expect(find.text('Year: Before 2000'), findsOneWidget);
      expect(find.text('0 MOVIES'), findsOneWidget);
      expect(find.byType(MovieListCard), findsNothing);
    });

    testWidgets('sort option changes the order of the results', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await tester.pumpWidget(
        buildTestApp(
          const SearchResultsScreen(initialSort: MovieSort.title),
        ),
      );
      expect(firstResultTitle(tester), 'Inception');

      await pickOption(tester, 'Sort: Title A–Z', 'Highest rating');
      expect(find.text('Sort: Highest rating'), findsOneWidget);
      expect(firstResultTitle(tester), 'Parasite');
    });
  });

  group('Navigation from Home', () {
    testWidgets('Top rated opens results sorted by rating; Back returns', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await pumpHome(tester);

      await tester.tap(find.text('Top rated'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchResultsScreen), findsOneWidget);
      expect(find.text('Sort: Highest rating'), findsOneWidget);
      expect(firstResultTitle(tester), 'Parasite');

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('What are we debating today?'), findsOneWidget);
    });

    testWidgets('Home search bar opens results for the typed query', (
      WidgetTester tester,
    ) async {
      setScreenSize(tester, const Size(412, 915));
      await pumpHome(tester);

      await tester.enterText(find.byType(TextField), 'inception');
      await tester.tap(find.text('GO'));
      await tester.pumpAndSettle();
      expect(find.text('1 RESULT FOR "INCEPTION"'), findsOneWidget);

      // Home in the bottom bar goes back to the Home screen.
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchResultsScreen), findsNothing);
      expect(find.text('What are we debating today?'), findsOneWidget);
    });
  });

  // Small, medium and large phones in portrait mode.
  const List<Size> phoneSizes = <Size>[
    Size(320, 568),
    Size(360, 640),
    Size(430, 932),
  ];

  for (final Size size in phoneSizes) {
    testWidgets(
      'SearchResultsScreen has no overflow on a ${size.width.toInt()}x'
      '${size.height.toInt()} screen',
      (WidgetTester tester) async {
        setScreenSize(tester, size);
        await tester.pumpWidget(
          buildTestApp(
            const SearchResultsScreen(initialQuery: 'a'),
          ),
        );

        // The longest picker (genres) must fit too.
        await pickOption(tester, 'Genre: Any', 'Any');

        await tester.scrollUntilVisible(
          find.text('END OF RESULTS'),
          200,
          scrollable: resultsList,
        );
        await tester.pumpAndSettle();
        expect(find.text('END OF RESULTS'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
