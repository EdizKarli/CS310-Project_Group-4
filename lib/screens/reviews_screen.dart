import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/counter_review.dart';
import '../models/review.dart';
import '../providers/auth_provider.dart';
import '../services/review_service.dart';
import '../services/settings_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_styles.dart';
import '../utils/text_utils.dart';
import '../widgets/common_widgets.dart';
import '../widgets/review_widgets.dart';
import 'counter_reviews_screen.dart';
import 'profile_screen.dart';

enum ReviewSort { newest, highestRating, mostLiked }

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({
    super.key,
    required this.movieId,
    required this.movieTitle,
  });

  /// ID of the movie in the `movies` collection, used to load its reviews.
  final String movieId;
  final String movieTitle;

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  /// All reviews of the movie, loaded from Firestore. Created once here (not
  /// in build) so the screen keeps a single listener.
  late final Stream<List<Review>> _reviewsStream;

  ReviewSort _sort = ReviewSort.newest;
  final SettingsService _settings = SettingsService();

  @override
  void initState() {
    super.initState();
    _reviewsStream =
        ReviewService.of(context).watchReviewsForMovie(widget.movieId);
    _loadSavedSort();
  }

  Future<void> _loadSavedSort() async {
    final String? saved = await _settings.loadReviewSort();
    if (!mounted || saved == null) return;
    for (final ReviewSort sort in ReviewSort.values) {
      if (sort.name == saved) {
        setState(() => _sort = sort);
        return;
      }
    }
  }

  List<Review> _sorted(List<Review> reviews) {
    final List<Review> list = List<Review>.of(reviews);
    switch (_sort) {
      case ReviewSort.newest:
        list.sort((a, b) => b.date.compareTo(a.date));
      case ReviewSort.highestRating:
        list.sort((a, b) => b.rating.compareTo(a.rating));
      case ReviewSort.mostLiked:
        list.sort((a, b) => b.likes.compareTo(a.likes));
    }
    return list;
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

  void _toggleLike(Review r) {
    final String? uid = _signedInUid();
    if (uid == null) return;
    _write((ReviewService service) => service.toggleReviewLike(r, uid));
  }

  void _toggleDislike(Review r) {
    final String? uid = _signedInUid();
    if (uid == null) return;
    _write((ReviewService service) => service.toggleReviewDislike(r, uid));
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

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _openCounterReviews(Review r) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CounterReviewsScreen(review: r),
      ),
    );
  }

  void _openFilterSheet() {
    const Map<ReviewSort, String> labels = <ReviewSort, String>{
      ReviewSort.newest: 'Newest first',
      ReviewSort.highestRating: 'Highest rating',
      ReviewSort.mostLiked: 'Most liked',
    };

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.all(AppSpacing.m),
                child: Text('Sort reviews', style: AppText.title),
              ),
              for (final ReviewSort option in ReviewSort.values)
                ListTile(
                  title: Text(labels[option]!, style: AppText.body),
                  trailing: option == _sort
                      ? const Icon(Icons.check, color: AppColors.red)
                      : null,
                  onTap: () {
                    setState(() => _sort = option);
                    _settings.saveReviewSort(option.name);
                    Navigator.pop(sheetContext);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  void _openChallengeSheet(Review r) {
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
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom +
                AppSpacing.m,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Challenge ${r.username}', style: AppText.title),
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
                  _postCounter(r, text);
                },
                child: const Text('Post Counter Review'),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? uid = context.select<AuthProvider?, String?>(
      (AuthProvider? auth) => auth?.currentUid,
    );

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
            Text(widget.movieTitle, style: AppText.title),
            const Text('Reviews', style: AppText.caption),
          ],
        ),
        actions: <Widget>[
          TextButton.icon(
            onPressed: _openFilterSheet,
            icon: const Icon(Icons.filter_list),
            label: const Text('Filter'),
          ),
        ],
      ),

      body: StreamBuilder<List<Review>>(
        stream: _reviewsStream,
        builder: (BuildContext context, AsyncSnapshot<List<Review>> snapshot) {
          if (snapshot.hasError) {
            return const DataStatus.error('Could not load reviews.');
          }
          if (!snapshot.hasData) {
            return const DataStatus.loading();
          }
          if (snapshot.data!.isEmpty) {
            return const DataStatus.empty(
              'No reviews yet. Be the first to write one!',
            );
          }
          final List<Review> reviews = _sorted(snapshot.data!);
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.m),
            itemCount: reviews.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.m),
            itemBuilder: (BuildContext context, int index) {
              final Review r = reviews[index];
              return _ReviewCard(
                key: ValueKey<String>(r.id),
                review: r,
                isLiked: r.isLikedBy(uid),
                isDisliked: r.isDislikedBy(uid),
                onLike: () => _toggleLike(r),
                onDislike: () => _toggleDislike(r),
                onCounterReviews: () => _openCounterReviews(r),
                onChallenge: () => _openChallengeSheet(r),
              );
            },
          );
        },
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (int index) {
          if (index == 1) {
            Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
            );
          } else {
            Navigator.popUntil(context, (Route<dynamic> route) => route.isFirst);
          }
        },
        destinations: const <Widget>[
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatefulWidget {
  const _ReviewCard({
    super.key,
    required this.review,
    required this.isLiked,
    required this.isDisliked,
    required this.onLike,
    required this.onDislike,
    required this.onCounterReviews,
    required this.onChallenge,
  });

  final Review review;
  final bool isLiked;
  final bool isDisliked;
  final VoidCallback onLike;
  final VoidCallback onDislike;
  final VoidCallback onCounterReviews;
  final VoidCallback onChallenge;

  @override
  State<_ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<_ReviewCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final Review r = widget.review;
    final bool isLong = r.text.length > 120;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AuthorRow(
              username: r.username,
              date: r.date,
              trailing: RatingBadge(rating: r.rating),
            ),
            const SizedBox(height: AppSpacing.s),

            Text(
              r.text,
              style: AppText.body,
              maxLines: _expanded ? null : 3,
              overflow: _expanded ? null : TextOverflow.ellipsis,
            ),
            if (isLong)
              TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                child: Text(_expanded ? 'Show less' : 'Read more'),
              ),
            const SizedBox(height: AppSpacing.s),

            Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.s,
              children: <Widget>[
                PillButton(
                  icon: Icons.thumb_up_alt_outlined,
                  label: 'Like ${r.likes}',
                  selected: widget.isLiked,
                  onTap: widget.onLike,
                ),
                PillButton(
                  icon: Icons.thumb_down_alt_outlined,
                  label: 'Dislike ${r.dislikes}',
                  selected: widget.isDisliked,
                  onTap: widget.onDislike,
                ),
                PillButton(
                  icon: Icons.forum_outlined,
                  label: countText(r.counterCount, 'Counter Review'),
                  onTap: widget.onCounterReviews,
                ),
                PillButton(
                  icon: Icons.bolt_rounded,
                  label: 'Challenge',
                  outlined: true,
                  onTap: widget.onChallenge,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
