import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/movie.dart';
import '../models/review.dart';
import '../providers/movie_provider.dart';
import '../services/review_service.dart';
import '../services/settings_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_styles.dart';
import '../utils/text_utils.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/auth_components.dart';
import '../widgets/common_widgets.dart';
import '../widgets/movie_widgets.dart';
import '../widgets/review_widgets.dart';
import 'counter_reviews_screen.dart';
import 'movie_detail_screen.dart';
import 'profile_screen.dart';
import 'reviews_screen.dart';
import 'search_results_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.username = 'cinedeb_user'});

  final String username;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();

  MovieSort _sort = MovieSort.popular;
  final SettingsService _settings = SettingsService();

  /// The most debated reviews, loaded from Firestore. Created once here (not
  /// in build) so the screen keeps a single listener.
  late final Stream<List<Review>> _hotDebatesStream;

  @override
  void initState() {
    super.initState();
    _hotDebatesStream = ReviewService.of(context).watchHotDebates();
    _loadSavedSort();
  }

  Future<void> _loadSavedSort() async {
    final String? saved = await _settings.loadHomeSort();
    if (!mounted || saved == null) return;
    for (final MovieSort sort in MovieSort.values) {
      if (sort.name == saved) {
        setState(() => _sort = sort);
        return;
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openMovie(Movie movie) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => MovieDetailScreen(movie: movie)),
    );
  }

  void _openSearch({String query = '', MovieSort sort = MovieSort.popular}) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SearchResultsScreen(
          initialQuery: query,
          initialSort: sort,
        ),
      ),
    );
  }

  void _submitSearch() {
    FocusScope.of(context).unfocus();
    _openSearch(query: _searchController.text.trim());
  }

  void _openProfile({int tab = 0}) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => ProfileScreen(initialTab: tab)),
    );
  }

  void _openReviews(Review review) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReviewsScreen(
          movieId: review.movieId,
          movieTitle: review.movieTitle,
        ),
      ),
    );
  }

  void _openCounterReviews(Review review) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CounterReviewsScreen(review: review),
      ),
    );
  }

  Future<void> _openSortSheet() async {
    final MovieSort? picked = await showSelectionSheet<MovieSort>(
      context: context,
      title: 'Sort movies',
      options: MovieSort.values,
      selected: _sort,
      labelOf: (MovieSort sort) => sort.label,
    );
    if (picked == null || !mounted) return;
    setState(() => _sort = picked);
    _settings.saveHomeSort(picked.name);
  }

  @override
  Widget build(BuildContext context) {
    // The shared movie list. Home rebuilds whenever it changes.
    final MovieProvider movieData = context.watch<MovieProvider>();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const BrandBadge(),
      ),
      // The Hot Debates listener sits outside the scrolling list.
      body: StreamBuilder<List<Review>>(
        stream: _hotDebatesStream,
        builder: (
          BuildContext context,
          AsyncSnapshot<List<Review>> debatesSnapshot,
        ) => _buildBody(debatesSnapshot, movieData),
      ),
      bottomNavigationBar: const AppBottomNav(),
    );
  }

  Widget _buildBody(
    AsyncSnapshot<List<Review>> debatesSnapshot,
    MovieProvider movieData,
  ) {
    final Widget? moviesStatus = _moviesStatus(movieData);
    final List<Movie> trending = trendingMovies(movieData.movies);
    final List<Movie> allMovies = sortMovies(movieData.movies, _sort);

    return ListView(
      padding: const EdgeInsets.only(
        top: AppSpacing.s,
        bottom: AppSpacing.m,
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: <Widget>[
        // Goes away by itself when the connection is back and fresh data
        // arrives.
        if (movieData.mayBeOutdated && movieData.movies.isNotEmpty) ...<Widget>[
          Padding(
            padding: AppSpacing.screen,
            child: OfflineBanner(lastUpdated: movieData.lastUpdated),
          ),
          const SizedBox(height: AppSpacing.m),
        ],
        Padding(padding: AppSpacing.screen, child: _buildGreeting()),
        const SizedBox(height: AppSpacing.m),
        Padding(padding: AppSpacing.screen, child: _buildSearchBar()),
        const SizedBox(height: AppSpacing.m),
        Padding(padding: AppSpacing.screen, child: _buildQuickAccess()),
        const SizedBox(height: AppSpacing.l),

        // Trending Now
        Padding(
          padding: AppSpacing.screen,
          child: SectionHeader(
            title: 'Trending Now',
            action: SeeAllButton(
              onPressed: () => _openSearch(sort: MovieSort.popular),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s),
        moviesStatus ?? _buildTrendingRow(trending),
        const SizedBox(height: AppSpacing.l),

        // Hot Debates
        const Padding(
          padding: AppSpacing.screen,
          child: SectionHeader(title: 'Hot Debates'),
        ),
        const SizedBox(height: AppSpacing.s),
        _buildHotDebates(debatesSnapshot),
        const SizedBox(height: AppSpacing.s),

        // All Movies
        Padding(
          padding: AppSpacing.screen,
          child: SectionHeader(
            title: 'All Movies',
            action: TextButton.icon(
              onPressed: _openSortSheet,
              icon: const Icon(Icons.sort, size: 18),
              label: Text('Sort: ${_sort.label}'),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s),
        for (final Movie movie in allMovies)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              0,
              AppSpacing.m,
              AppSpacing.m,
            ),
            child: MovieListCard(
              movie: movie,
              onTap: () => _openMovie(movie),
            ),
          ),
      ],
    );
  }

  // A message in place of the movies while they load, when loading failed or
  // when there are none. Null when the movies can be shown.
  Widget? _moviesStatus(MovieProvider movieData) {
    if (movieData.hasError) {
      return _statusText(movieData.errorMessage!);
    }
    if (movieData.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.l),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    // Offline with nothing saved yet does not mean there are no movies.
    if (movieData.isEmpty && movieData.mayBeOutdated) {
      return _offlineNoMovies(movieData);
    }
    if (movieData.isEmpty) {
      return _statusText('No movies yet.');
    }
    return null;
  }

  Widget _offlineNoMovies(MovieProvider movieData) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.l,
      ),
      child: Column(
        children: <Widget>[
          const Text(
            'You are offline and no movies are saved on this phone yet.',
            style: AppText.bodySecondary,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s),
          TextButton.icon(
            onPressed: movieData.retry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildHotDebates(AsyncSnapshot<List<Review>> snapshot) {
    if (snapshot.hasError) {
      return const DataStatus.error('Could not load debates.');
    }
    if (!snapshot.hasData) {
      return const DataStatus.loading();
    }
    final List<Review> debates = snapshot.data!;
    if (debates.isEmpty) {
      return const DataStatus.empty(
        'No debates yet. Challenge a review to start one!',
      );
    }
    return Column(
      children: <Widget>[
        for (final Review review in debates)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              0,
              AppSpacing.m,
              AppSpacing.m,
            ),
            child: _HotDebateCard(
              review: review,
              onOpen: () => _openReviews(review),
              onCounterReviews: () => _openCounterReviews(review),
              onChallenge: () => _openCounterReviews(review),
            ),
          ),
      ],
    );
  }

  Widget _statusText(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.l,
      ),
      child: Text(text, style: AppText.bodySecondary),
    );
  }

  Widget _buildGreeting() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'WELCOME BACK, @${widget.username.toUpperCase()}',
          style: AppText.overline,
        ),
        const SizedBox(height: AppSpacing.xs),
        const Text('What are we debating today?', style: AppText.h2),
      ],
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _submitSearch(),
      style: AppText.body,
      decoration: InputDecoration(
        hintText: 'Search by title, year or rating',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.xs),
          child: TextButton(onPressed: _submitSearch, child: const Text('GO')),
        ),
      ),
    );
  }

  Widget _buildQuickAccess() {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: QuickAccessTile(
                icon: Icons.star_outline_rounded,
                label: 'Top rated',
                onTap: () => _openSearch(sort: MovieSort.rating),
              ),
            ),
            const SizedBox(width: AppSpacing.s),
            Expanded(
              child: QuickAccessTile(
                icon: Icons.calendar_month_outlined,
                label: 'New releases',
                onTap: () => _openSearch(sort: MovieSort.newest),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s),
        Row(
          children: <Widget>[
            Expanded(
              child: QuickAccessTile(
                icon: Icons.rate_review_outlined,
                label: 'My reviews',
                onTap: () => _openProfile(tab: 0),
              ),
            ),
            const SizedBox(width: AppSpacing.s),
            Expanded(
              child: QuickAccessTile(
                icon: Icons.bolt_rounded,
                label: 'My counters',
                onTap: () => _openProfile(tab: 1),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTrendingRow(List<Movie> movies) {
    // A Row inside a horizontal scroll view takes the height of its tallest
    // tile, so it never overflows when the text size changes.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: AppSpacing.screen,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (int i = 0; i < movies.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: AppSpacing.m - AppSpacing.xs),
            TrendingMovieTile(
              movie: movies[i],
              onTap: () => _openMovie(movies[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _HotDebateCard extends StatelessWidget {
  const _HotDebateCard({
    required this.review,
    required this.onOpen,
    required this.onCounterReviews,
    required this.onChallenge,
  });

  final Review review;
  final VoidCallback onOpen;
  final VoidCallback onCounterReviews;
  final VoidCallback onChallenge;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.local_fire_department_outlined,
                    size: 16,
                    color: AppColors.red,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      review.movieTitle.toUpperCase(),
                      style: AppText.overline.copyWith(color: AppColors.red),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s),
              AuthorRow(
                username: review.username,
                date: review.date,
                trailing: RatingBadge(rating: review.rating),
              ),
              const SizedBox(height: AppSpacing.s),
              Text(
                review.text,
                style: AppText.body,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.m),
              Wrap(
                spacing: AppSpacing.s,
                runSpacing: AppSpacing.s,
                children: <Widget>[
                  PillButton(
                    icon: Icons.forum_outlined,
                    label: countText(review.counterCount, 'Counter Review'),
                    onTap: onCounterReviews,
                  ),
                  PillButton(
                    icon: Icons.bolt_rounded,
                    label: 'Challenge',
                    outlined: true,
                    onTap: onChallenge,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
