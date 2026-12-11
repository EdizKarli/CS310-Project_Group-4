import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/counter_review.dart';
import '../models/movie.dart';
import '../models/review.dart';
import '../providers/auth_provider.dart';
import '../services/movie_service.dart';
import '../services/review_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_styles.dart';
import '../widgets/common_widgets.dart';
import '../widgets/review_widgets.dart';
import 'counter_reviews_screen.dart';
import 'login_screen.dart';
import 'write_review_screen.dart';

// The user's own page: stats, their reviews and counters, and log out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.initialTab = 0});

  /// Tab shown first: 0 = My Reviews, 1 = My Counters.
  final int initialTab;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late int _tab = widget.initialTab;

  // The signed-in user's reviews and counter reviews, loaded from Firestore
  // by their uid. Created once here (not in build) so the screen keeps a
  // single listener for each.
  late final Stream<List<Review>> _reviewsStream;
  late final Stream<List<CounterReview>> _countersStream;

  @override
  void initState() {
    super.initState();
    final String? uid = context.read<AuthProvider?>()?.currentUid;
    final ReviewService service = ReviewService.of(context);

    // Profile is only reachable when signed in; without a user there is
    // nothing to load.
    _reviewsStream = uid == null
        ? Stream<List<Review>>.value(const <Review>[])
        : service.watchReviewsByUser(uid);
    _countersStream = uid == null
        ? Stream<List<CounterReview>>.value(const <CounterReview>[])
        : service.watchCounterReviewsByUser(uid);
  }

  // Adds up the likes from both reviews and counter reviews.
  int _totalLikes(List<Review> reviews, List<CounterReview> counters) {
    int total = 0;
    for (final Review r in reviews) {
      total += r.likes;
    }
    for (final CounterReview c in counters) {
      total += c.likes;
    }
    return total;
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _write(
    Future<void> Function(ReviewService service) action, {
    required String success,
  }) async {
    try {
      await action(ReviewService.of(context));
      if (mounted) _showMessage(success);
    } on ReviewServiceException catch (e) {
      if (mounted) _showMessage(e.message);
    }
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

  Future<void> _deleteCounter(CounterReview counter) async {
    final bool confirmed = await confirmDelete(
      context,
      title: 'Delete this counter review?',
      message: 'This cannot be undone.',
    );
    if (!confirmed || !mounted) return;
    await _write(
      (ReviewService service) => service.deleteCounterReview(counter),
      success: 'Counter review deleted',
    );
  }

  Future<void> _editReview(Review review) async {
    Movie? movie;
    try {
      movie = await MovieService().getMovie(review.movieId);
    } catch (_) {
      if (mounted) _showMessage('Could not open the review. Please try again.');
      return;
    }
    if (!mounted) return;
    if (movie == null) {
      _showMessage('This movie could not be found.');
      return;
    }
    final Movie found = movie;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => WriteReviewScreen(movie: found, existingReview: review),
      ),
    );
  }

  void _openCounters(CounterReviewsScreen screen) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  // Asks first, then goes back to Login and clears the screens behind it.
  Future<void> _confirmLogOut() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to log in again to use CineDeb.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    // Stop here if the user tapped Cancel.
    if (confirmed != true || !mounted) return;

    final AuthProvider? auth = context.read<AuthProvider?>();
    if (auth == null) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (Route<dynamic> route) => false,
      );
      return;
    }

    final bool ok = await auth.signOut();
    if (!mounted) return;

    if (!ok) {
      _showMessage(auth.errorMessage ?? 'Could not log out. Please try again.');
      return;
    }

    // Return to the root AuthGate (now showing LoginScreen) so Back cannot
    // return to any protected screen.
    Navigator.popUntil(context, (Route<dynamic> route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final AppUser? currentUser = context.select<AuthProvider?, AppUser?>(
      (AuthProvider? auth) => auth?.user,
    );
    final bool isBusy = context.select<AuthProvider?, bool>(
      (AuthProvider? auth) => auth?.isBusy ?? false,
    );

    final String username = currentUser?.handle ?? 'cinedeb_user';
    final DateTime? joinDate = currentUser?.createdAt;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false, // no back arrow, this is a main tab
        title: const Text('Profile'),
        actions: <Widget>[
          TextButton.icon(
            onPressed: isBusy ? null : _confirmLogOut,
            icon: const Icon(Icons.logout),
            label: const Text('Log Out'),
          ),
        ],
      ),
      body: StreamBuilder<List<Review>>(
        stream: _reviewsStream,
        builder: (BuildContext context, AsyncSnapshot<List<Review>> reviews) {
          return StreamBuilder<List<CounterReview>>(
            stream: _countersStream,
            builder: (
              BuildContext context,
              AsyncSnapshot<List<CounterReview>> counters,
            ) {
              return _buildBody(
                username: username,
                joinDate: joinDate,
                reviews: reviews,
                counters: counters,
              );
            },
          );
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 1,
        onDestinationSelected: (int index) {
          // Home goes back to the first screen.
          if (index == 0) {
            Navigator.popUntil(context, (Route<dynamic> route) => route.isFirst);
          }
        },
        destinations: const <Widget>[
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }

  Widget _buildBody({
    required String username,
    required DateTime? joinDate,
    required AsyncSnapshot<List<Review>> reviews,
    required AsyncSnapshot<List<CounterReview>> counters,
  }) {
    final List<Review> myReviews = reviews.data ?? const <Review>[];
    final List<CounterReview> myCounters =
        counters.data ?? const <CounterReview>[];

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.m),
      children: <Widget>[
        _ProfileHeader(username: username, joinDate: joinDate),
        const SizedBox(height: AppSpacing.m),
        Row(
          children: <Widget>[
            Expanded(
              child: _StatBox(value: myReviews.length, label: 'Reviews'),
            ),
            const SizedBox(width: AppSpacing.s),
            Expanded(
              child: _StatBox(value: myCounters.length, label: 'Counters'),
            ),
            const SizedBox(width: AppSpacing.s),
            Expanded(
              child: _StatBox(
                value: _totalLikes(myReviews, myCounters),
                label: 'Likes',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.l),
        // Switch between My Reviews and My Counters.
        SegmentedButton<int>(
          segments: const <ButtonSegment<int>>[
            ButtonSegment<int>(value: 0, label: Text('My Reviews')),
            ButtonSegment<int>(value: 1, label: Text('My Counters')),
          ],
          selected: <int>{_tab},
          showSelectedIcon: false,
          onSelectionChanged: (Set<int> s) => setState(() => _tab = s.first),
        ),
        const SizedBox(height: AppSpacing.m),
        if (_tab == 0)
          ..._buildReviewList(reviews)
        else
          ..._buildCounterList(counters),
      ],
    );
  }

  // Cards for the My Reviews tab.
  List<Widget> _buildReviewList(AsyncSnapshot<List<Review>> snapshot) {
    if (snapshot.hasError) {
      return const <Widget>[DataStatus.error('Could not load your reviews.')];
    }
    if (!snapshot.hasData) {
      return const <Widget>[DataStatus.loading()];
    }
    if (snapshot.data!.isEmpty) {
      return const <Widget>[
        DataStatus.empty('You have not written any reviews yet.'),
      ];
    }
    return <Widget>[
      for (final Review review in snapshot.data!)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.m),
          child: GestureDetector(
            onTap: () => _openCounters(CounterReviewsScreen(review: review)),
            child: _ProfileItemCard(
              key: ValueKey<String>(review.id),
              title: review.movieTitle,
              subtitle: formatDate(review.date),
              text: review.text,
              rating: review.rating,
              likes: review.likes,
              counterCount: review.counterCount,
              onEdit: () => _editReview(review),
              onDelete: () => _deleteReview(review),
            ),
          ),
        ),
    ];
  }

  // Cards for the My Counters tab.
  List<Widget> _buildCounterList(AsyncSnapshot<List<CounterReview>> snapshot) {
    if (snapshot.hasError) {
      return const <Widget>[
        DataStatus.error('Could not load your counter reviews.'),
      ];
    }
    if (!snapshot.hasData) {
      return const <Widget>[DataStatus.loading()];
    }
    if (snapshot.data!.isEmpty) {
      return const <Widget>[
        DataStatus.empty('You have not written any counter reviews yet.'),
      ];
    }
    return <Widget>[
      for (final CounterReview counter in snapshot.data!)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.m),
          child: GestureDetector(
            onTap: () => _openCounters(
              CounterReviewsScreen.forCounter(counter: counter),
            ),
            child: _ProfileItemCard(
              key: ValueKey<String>(counter.id),
              title: counter.movieTitle,
              subtitle: 'On ${counter.reviewUsername}\'s review · '
                  '${formatDate(counter.date)}',
              text: counter.text,
              likes: counter.likes,
              onDelete: () => _deleteCounter(counter),
            ),
          ),
        ),
    ];
  }
}

// Avatar, username and join date at the top.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.username, required this.joinDate});

  final String username;

  /// When the account was created; not shown if unknown.
  final DateTime? joinDate;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        CircleAvatar(
          radius: 32,
          backgroundColor: AppColors.red,
          child: Text(
            username[0].toUpperCase(),
            style: AppText.h2,
          ),
        ),
        const SizedBox(width: AppSpacing.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('@$username', style: AppText.h2),
              if (joinDate != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text('Joined ${formatDate(joinDate!)}', style: AppText.caption),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// One of the three number boxes (Reviews, Counters, Likes).
class _StatBox extends StatelessWidget {
  const _StatBox({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.m),
        child: Column(
          children: <Widget>[
            Text('$value', style: AppText.h2.copyWith(color: AppColors.red)),
            const SizedBox(height: AppSpacing.xs),
            Text(label, style: AppText.caption),
          ],
        ),
      ),
    );
  }
}

// Card used in both tabs. Rating and counter count only show for reviews.
class _ProfileItemCard extends StatelessWidget {
  const _ProfileItemCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.text,
    required this.likes,
    required this.onDelete,
    this.onEdit,
    this.rating,
    this.counterCount,
  });

  final String title;
  final String subtitle;
  final String text;
  final int likes;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;
  final int? rating;
  final int? counterCount;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: AppText.title),
                      Text(subtitle, style: AppText.caption),
                    ],
                  ),
                ),
                if (rating != null) RatingBadge(rating: rating!),
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            Text(
              text,
              style: AppText.body,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.m),
            Row(
              children: <Widget>[
                const Icon(Icons.thumb_up_alt_outlined,
                    size: 16, color: AppColors.textSecondary),
                const SizedBox(width: AppSpacing.xs),
                Text('$likes', style: AppText.caption),
                if (counterCount != null) ...<Widget>[
                  const SizedBox(width: AppSpacing.m),
                  const Icon(Icons.forum_outlined,
                      size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpacing.xs),
                  Text('$counterCount counter reviews', style: AppText.caption),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                if (onEdit != null) ...<Widget>[
                  PillButton(
                    icon: Icons.edit_outlined,
                    label: 'Edit',
                    onTap: onEdit!,
                  ),
                  const SizedBox(width: AppSpacing.s),
                ],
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
