import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/counter_review.dart';
import '../models/movie.dart';
import '../models/review.dart';
import '../providers/auth_provider.dart';
import '../providers/movie_provider.dart';
import '../services/review_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_styles.dart';
import '../utils/text_utils.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/common_widgets.dart';
import '../widgets/movie_widgets.dart';
import '../widgets/review_widgets.dart';
import 'counter_reviews_screen.dart';
import 'reviews_screen.dart';
import 'write_review_screen.dart';

/// Shows one movie: poster, release year, genres, average rating, summary
/// and its top reviews. Opened from the Home and Search Results screens.
class MovieDetailScreen extends StatefulWidget {
  const MovieDetailScreen({super.key, required this.movie});

  final Movie movie;

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  /// How many reviews are shown here before "See all".
  static const int _topReviewCount = 3;

  /// This movie's reviews, loaded from Firestore. Created once here (not in
  /// build) so the screen keeps a single listener.
  late final Stream<List<Review>> _reviewsStream;

  @override
  void initState() {
    super.initState();
    _reviewsStream =
        ReviewService.of(context).watchReviewsForMovie(widget.movie.id);
  }

  /// The signed-in user's own review first, then the most liked ones.
  List<Review> _topReviews(List<Review> reviews, String? uid) {
    final List<Review> list = List<Review>.of(reviews)
      ..sort((Review a, Review b) {
        final bool aOwn = a.isWrittenBy(uid);
        if (aOwn != b.isWrittenBy(uid)) return aOwn ? -1 : 1;
        return b.likes.compareTo(a.likes);
      });
    return list.take(_topReviewCount).toList();
  }

  /// The movie with its counts worked out from the loaded reviews, so the
  /// header stays correct while reviews are added or removed.
  Movie _withLiveCounts(Movie movie, List<Review>? reviews) {
    if (reviews == null) return movie;
    return movie.copyWith(
      reviewCount: reviews.length,
      ratingTotal: reviews.fold<int>(0, (int sum, Review r) => sum + r.rating),
      debateCount:
          reviews.fold<int>(0, (int sum, Review r) => sum + r.counterCount),
    );
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _write(
    Future<void> Function(ReviewService service) action, {
    String? success,
  }) async {
    try {
      await action(ReviewService.of(context));
      if (success != null && mounted) _showMessage(success);
    } on ReviewServiceException catch (e) {
      if (mounted) _showMessage(e.message);
    }
  }

  String? _signedInUid() {
    final String? uid = context.read<AuthProvider?>()?.currentUid;
    if (uid == null) _showMessage('Please log in first.');
    return uid;
  }

  void _toggleLike(Review review) {
    final String? uid = _signedInUid();
    if (uid == null) return;
    _write((ReviewService service) => service.toggleReviewLike(review, uid));
  }

  void _toggleDislike(Review review) {
    final String? uid = _signedInUid();
    if (uid == null) return;
    _write((ReviewService service) => service.toggleReviewDislike(review, uid));
  }

  Future<void> _deleteReview(Review review) async {
    final bool confirmed = await confirmDelete(
      context,
      title: 'Delete this review?',
      message: 'Counter reviews written against it will stay, but your '
          'review will show as deleted.',
    );
    if (!confirmed || !mounted) return;
    await _write(
      (ReviewService service) => service.deleteReview(review),
      success: 'Review deleted',
    );
  }

  Future<void> _postCounter(Review review, String text) async {
    final String? uid = _signedInUid();
    if (uid == null) return;
    final CounterReview counter = CounterReview(
      id: '',
      reviewId: review.id,
      movieId: review.movieId,
      movieTitle: review.movieTitle,
      reviewUsername: review.username,
      userId: uid,
      username: context.read<AuthProvider?>()?.currentHandle ?? 'unknown',
      text: text,
      createdAt: DateTime.now(),
    );
    await _write(
      (ReviewService service) => service.addCounterReview(counter),
      success: 'Counter review posted',
    );
  }

  void _openChallengeSheet(Review review) {
    final TextEditingController controller = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.m,
            right: AppSpacing.m,
            top: AppSpacing.m,
            bottom:
                MediaQuery.of(sheetContext).viewInsets.bottom + AppSpacing.m,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Challenge ${review.username}', style: AppText.title),
              const SizedBox(height: AppSpacing.m),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Write your counter review...',
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              ElevatedButton(
                onPressed: () {
                  final String text = controller.text.trim();
                  if (text.isEmpty) return;
                  Navigator.pop(sheetContext);
                  _postCounter(review, text);
                },
                child: const Text('Post Counter Review'),
              ),
            ],
          ),
        );
      },
    );
  }

  Review? _ownReview(List<Review>? reviews, String? uid) {
    if (reviews == null || uid == null) return null;
    for (final Review review in reviews) {
      if (review.isWrittenBy(uid)) return review;
    }
    return null;
  }

  // A saved review shows up in the list by itself, because the list listens
  // to Firestore.
  void _openWriteReview(Review? ownReview) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => WriteReviewScreen(
          movie: widget.movie,
          existingReview: ownReview,
        ),
      ),
    );
  }

  void _openAllReviews() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReviewsScreen(
          movieId: widget.movie.id,
          movieTitle: widget.movie.title,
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

  @override
  Widget build(BuildContext context) {
    final String? uid = context.select<AuthProvider?, String?>(
      (AuthProvider? auth) => auth?.currentUid,
    );
    // The newest version of this movie from the shared movie list, so a
    // change made elsewhere (e.g. its summary or poster) shows up here too.
    final Movie latest = context.select<MovieProvider?, Movie?>(
          (MovieProvider? movies) => movies?.movieById(widget.movie.id),
        ) ??
        widget.movie;

    return StreamBuilder<List<Review>>(
      stream: _reviewsStream,
      builder: (BuildContext context, AsyncSnapshot<List<Review>> snapshot) {
        return _buildPage(snapshot, uid, latest);
      },
    );
  }

  Widget _buildPage(
    AsyncSnapshot<List<Review>> snapshot,
    String? uid,
    Movie latest,
  ) {
    final List<Review>? reviews = snapshot.hasError ? null : snapshot.data;
    final Movie movie = _withLiveCounts(latest, reviews);
    final Review? ownReview = _ownReview(reviews, uid);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              movie.title,
              style: AppText.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const Text('Movie Details', style: AppText.caption),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: <Widget>[
          _MovieHeader(movie: movie),
          const SizedBox(height: AppSpacing.l),

          // Summary
          const SectionHeader(title: 'Summary'),
          const SizedBox(height: AppSpacing.s),
          Text(
            movie.summary.isEmpty ? 'No summary yet.' : movie.summary,
            style: movie.summary.isEmpty ? AppText.bodySecondary : AppText.body,
          ),
          const SizedBox(height: AppSpacing.l),

          ElevatedButton.icon(
            onPressed: () => _openWriteReview(ownReview),
            icon: Icon(
              ownReview == null
                  ? Icons.rate_review_outlined
                  : Icons.edit_outlined,
            ),
            label: Text(
              ownReview == null ? 'Write a Review' : 'Edit Your Review',
            ),
          ),
          const SizedBox(height: AppSpacing.l),

          // Top Reviews
          SectionHeader(
            title: 'Top Reviews',
            action: SeeAllButton(
              label: 'See all (${movie.reviewCount})',
              onPressed: _openAllReviews,
            ),
          ),
          const SizedBox(height: AppSpacing.s),
          ..._buildTopReviews(snapshot, uid),
        ],
      ),
      bottomNavigationBar: const AppBottomNav(),
    );
  }

  List<Widget> _buildTopReviews(
    AsyncSnapshot<List<Review>> snapshot,
    String? uid,
  ) {
    if (snapshot.hasError) {
      return const <Widget>[DataStatus.error('Could not load reviews.')];
    }
    if (!snapshot.hasData) {
      return const <Widget>[DataStatus.loading()];
    }
    if (snapshot.data!.isEmpty) {
      return const <Widget>[
        DataStatus.empty('No reviews yet. Be the first to write one!'),
      ];
    }
    return <Widget>[
      for (final Review review in _topReviews(snapshot.data!, uid))
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.m),
          child: _TopReviewCard(
            review: review,
            isOwn: review.isWrittenBy(uid),
            isLiked: review.isLikedBy(uid),
            isDisliked: review.isDislikedBy(uid),
            onLike: () => _toggleLike(review),
            onDislike: () => _toggleDislike(review),
            onCounterReviews: () => _openCounterReviews(review),
            onChallenge: () => _openChallengeSheet(review),
            onDelete: () => _deleteReview(review),
          ),
        ),
    ];
  }
}

/// Poster on the left, title, year, genres and rating on the right.
class _MovieHeader extends StatelessWidget {
  const _MovieHeader({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // The poster takes about a third of the width (96–140 px),
        // so the text column still has room on small phones.
        final double posterWidth =
            (constraints.maxWidth * 0.36).clamp(96.0, 140.0).toDouble();

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            MoviePoster(
              imageUrl: movie.posterUrl,
              width: posterWidth,
              height: posterWidth * 1.5,
            ),
            const SizedBox(width: AppSpacing.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(movie.title, style: AppText.h2),
                  const SizedBox(height: AppSpacing.xs),
                  Text('RELEASED ${movie.year}', style: AppText.overline),
                  const SizedBox(height: AppSpacing.s),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      for (final String genre in movie.genres)
                        _GenreTag(label: genre),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.m),
                  MovieRatingBox(rating: movie.rating),
                  const SizedBox(height: AppSpacing.s),
                  Text(
                    '${countText(movie.reviewCount, 'REVIEW', 'REVIEWS')} · '
                    '${countText(movie.debateCount, 'DEBATE', 'DEBATES')}',
                    style: AppText.overline,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Small rounded label for one genre, e.g. "Sci-Fi".
class _GenreTag extends StatelessWidget {
  const _GenreTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(AppRadius.l),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(label, style: AppText.caption.copyWith(color: AppColors.white)),
    );
  }
}

/// Short review card: author, rating, the first lines of the text and the
/// like / dislike / counter review buttons. Own reviews also get "Delete".
class _TopReviewCard extends StatelessWidget {
  const _TopReviewCard({
    required this.review,
    required this.isOwn,
    required this.isLiked,
    required this.isDisliked,
    required this.onLike,
    required this.onDislike,
    required this.onCounterReviews,
    required this.onChallenge,
    required this.onDelete,
  });

  final Review review;
  final bool isOwn;
  final bool isLiked;
  final bool isDisliked;
  final VoidCallback onLike;
  final VoidCallback onDislike;
  final VoidCallback onCounterReviews;
  final VoidCallback onChallenge;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AuthorRow(
              username: review.username,
              date: review.date,
              trailing: RatingBadge(rating: review.rating),
            ),
            const SizedBox(height: AppSpacing.s),
            Text(
              review.text,
              style: AppText.body,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.m),
            Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.s,
              children: <Widget>[
                PillButton(
                  icon: Icons.thumb_up_alt_outlined,
                  label: 'Like ${review.likes}',
                  selected: isLiked,
                  onTap: onLike,
                ),
                PillButton(
                  icon: Icons.thumb_down_alt_outlined,
                  label: 'Dislike ${review.dislikes}',
                  selected: isDisliked,
                  onTap: onDislike,
                ),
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
                if (isOwn)
                  PillButton(
                    icon: Icons.delete_outline,
                    label: 'Delete',
                    outlined: true,
                    onTap: onDelete,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
