import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/counter_review.dart';
import '../models/review.dart';
import '../providers/auth_provider.dart';
import '../services/review_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_styles.dart';
import '../utils/text_utils.dart';
import '../widgets/common_widgets.dart';
import '../widgets/review_widgets.dart';
import 'profile_screen.dart';

// Shows one review at the top and all the counter reviews written against it.
class CounterReviewsScreen extends StatefulWidget {
  CounterReviewsScreen({super.key, required Review review})
      : reviewId = review.id,
        reviewUsername = review.username,
        initialReview = review;

  CounterReviewsScreen.forCounter({super.key, required CounterReview counter})
      : reviewId = counter.reviewId,
        reviewUsername = counter.reviewUsername,
        initialReview = null;

  final String reviewId;
  final String reviewUsername;
  final Review? initialReview;

  @override
  State<CounterReviewsScreen> createState() => _CounterReviewsScreenState();
}

class _CounterReviewsScreenState extends State<CounterReviewsScreen> {
  // Created once here (not in build) so the screen keeps a single listener.
  late final Stream<Review?> _reviewStream;
  late final Stream<List<CounterReview>> _countersStream;

  @override
  void initState() {
    super.initState();
    final ReviewService service = ReviewService.of(context);
    _reviewStream = service.watchReview(widget.reviewId);
    _countersStream = service.watchCounterReviewsFor(widget.reviewId);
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

  void _toggleLike(CounterReview c) {
    final String? uid = _signedInUid();
    if (uid == null) return;
    _write((ReviewService service) => service.toggleCounterLike(c, uid));
  }

  void _toggleDislike(CounterReview c) {
    final String? uid = _signedInUid();
    if (uid == null) return;
    _write((ReviewService service) => service.toggleCounterDislike(c, uid));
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

  // Small message that pops up at the bottom of the screen.
  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // Opens a panel from the bottom where you can write a counter review.
  void _openChallengeSheet(Review review) {
    final TextEditingController controller = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true, // so the panel moves up with the keyboard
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
                  // Don't post empty counter reviews.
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

  @override
  Widget build(BuildContext context) {
    final String? uid = context.select<AuthProvider?, String?>(
      (AuthProvider? auth) => auth?.currentUid,
    );

    return StreamBuilder<Review?>(
      stream: _reviewStream,
      builder: (BuildContext context, AsyncSnapshot<Review?> reviewSnapshot) {
        final bool reviewLoaded =
            reviewSnapshot.connectionState != ConnectionState.waiting;
        final bool deleted = reviewLoaded &&
            !reviewSnapshot.hasError &&
            reviewSnapshot.data == null;
        final Review? review =
            deleted ? null : (reviewSnapshot.data ?? widget.initialReview);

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
                const Text('Counter Reviews', style: AppText.title),
                Text(
                  deleted
                      ? 'on a deleted review'
                      : 'on ${widget.reviewUsername}\'s review',
                  style: AppText.caption,
                ),
              ],
            ),
          ),

          // Original review first, then the list of counter reviews.
          body: StreamBuilder<List<CounterReview>>(
            stream: _countersStream,
            builder: (
              BuildContext context,
              AsyncSnapshot<List<CounterReview>> snapshot,
            ) {
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.m),
                children: <Widget>[
                  _buildOriginal(
                    review,
                    deleted: deleted,
                    failed: reviewSnapshot.hasError,
                  ),
                  const SizedBox(height: AppSpacing.l),
                  _buildCounters(snapshot, uid),
                ],
              );
            },
          ),

          bottomNavigationBar: NavigationBar(
            selectedIndex: 0,
            onDestinationSelected: (int index) {
              // Profile opens on top, Home goes back to the first screen.
              if (index == 1) {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                );
              } else {
                Navigator.popUntil(
                  context,
                  (Route<dynamic> route) => route.isFirst,
                );
              }
            },
            destinations: const <Widget>[
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: 'Profile',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOriginal(
    Review? review, {
    required bool deleted,
    required bool failed,
  }) {
    if (deleted) return const _DeletedReviewCard();
    if (review == null) {
      return failed
          ? const DataStatus.error('Could not load the review.')
          : const DataStatus.loading();
    }
    return _OriginalReviewCard(
      review: review,
      onChallenge: () => _openChallengeSheet(review),
    );
  }

  // Title with the count, then one card for each counter review (or the
  // loading, empty or error message).
  Widget _buildCounters(
    AsyncSnapshot<List<CounterReview>> snapshot,
    String? uid,
  ) {
    final Widget content;
    String title = 'Counter Reviews';

    if (snapshot.hasError) {
      content = const DataStatus.error('Could not load counter reviews.');
    } else if (!snapshot.hasData) {
      content = const DataStatus.loading();
    } else if (snapshot.data!.isEmpty) {
      title = '0 Counter Reviews';
      content = const DataStatus.empty(
        'No counter reviews yet. Be the first to challenge!',
      );
    } else {
      final List<CounterReview> counters = snapshot.data!;
      title = countText(counters.length, 'Counter Review');
      content = Column(
        children: <Widget>[
          for (final CounterReview c in counters)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.m),
              child: _CounterReviewCard(
                key: ValueKey<String>(c.id),
                counter: c,
                isLiked: c.isLikedBy(uid),
                isDisliked: c.isDislikedBy(uid),
                onLike: () => _toggleLike(c),
                onDislike: () => _toggleDislike(c),
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: AppText.title),
        const SizedBox(height: AppSpacing.s),
        content,
      ],
    );
  }
}

// The review being challenged, with a red border so it stands out.
class _OriginalReviewCard extends StatelessWidget {
  const _OriginalReviewCard({required this.review, required this.onChallenge});

  final Review review;
  final VoidCallback onChallenge;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.l),
        side: const BorderSide(color: AppColors.red),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'ORIGINAL REVIEW',
              style: AppText.caption.copyWith(color: AppColors.red),
            ),
            const SizedBox(height: AppSpacing.s),
            AuthorRow(
              username: review.username,
              date: review.date,
              trailing: RatingBadge(rating: review.rating),
            ),
            const SizedBox(height: AppSpacing.s),
            // Full text here, no "Read more" needed.
            Text(review.text, style: AppText.body),
            const SizedBox(height: AppSpacing.m),
            PillButton(
              icon: Icons.bolt_rounded,
              label: 'Challenge',
              outlined: true,
              onTap: onChallenge,
            ),
          ],
        ),
      ),
    );
  }
}

class _DeletedReviewCard extends StatelessWidget {
  const _DeletedReviewCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.l),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('ORIGINAL REVIEW', style: AppText.caption),
            const SizedBox(height: AppSpacing.s),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.delete_outline,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.s),
                Text(
                  '[deleted]',
                  style: AppText.title.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            const Text(
              'The author deleted this review.',
              style: AppText.bodySecondary,
            ),
          ],
        ),
      ),
    );
  }
}

// A single counter review with Like and Dislike buttons.
class _CounterReviewCard extends StatefulWidget {
  const _CounterReviewCard({
    super.key,
    required this.counter,
    required this.isLiked,
    required this.isDisliked,
    required this.onLike,
    required this.onDislike,
  });

  final CounterReview counter;
  final bool isLiked;
  final bool isDisliked;
  final VoidCallback onLike;
  final VoidCallback onDislike;

  @override
  State<_CounterReviewCard> createState() => _CounterReviewCardState();
}

class _CounterReviewCardState extends State<_CounterReviewCard> {
  // Becomes true after "Read more" is tapped.
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final CounterReview c = widget.counter;
    final bool isLong =
        c.text.length > 120; // long texts get a "Read more" button

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AuthorRow(username: c.username, date: c.date),
            const SizedBox(height: AppSpacing.s),
            Text(
              c.text,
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
                  label: 'Like ${c.likes}',
                  selected: widget.isLiked,
                  onTap: widget.onLike,
                ),
                PillButton(
                  icon: Icons.thumb_down_alt_outlined,
                  label: 'Dislike ${c.dislikes}',
                  selected: widget.isDisliked,
                  onTap: widget.onDislike,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
