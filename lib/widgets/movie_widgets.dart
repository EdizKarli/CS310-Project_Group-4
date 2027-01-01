import 'package:material_ui/material_ui.dart';

import '../models/movie.dart';
import '../utils/app_colors.dart';
import '../utils/app_styles.dart';
import '../utils/text_utils.dart';

/// Movie poster. Shows a placeholder box when there is no image.
class MoviePoster extends StatelessWidget {
  const MoviePoster({
    super.key,
    this.imageUrl,
    this.width = 56,
    this.height = 84,
  });

  final String? imageUrl;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null) return _placeholder();

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.s),
      child: Image.network(
        imageUrl!,
        width: width,
        height: height,
        fit: BoxFit.cover,
        loadingBuilder: (_, Widget child, ImageChunkEvent? progress) =>
            progress == null ? child : _placeholder(),
        errorBuilder: (_, _, _) => _placeholder(),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.s),
        border: Border.all(color: AppColors.border),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppColors.surfaceLight, AppColors.surface],
        ),
      ),
      child: Icon(
        Icons.movie_outlined,
        size: width * 0.4,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// Average movie rating shown as "8.4/10".
class MovieRatingBox extends StatelessWidget {
  const MovieRatingBox({super.key, required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.redSoft,
        borderRadius: BorderRadius.circular(AppRadius.l),
      ),
      child: Text.rich(
        TextSpan(
          children: <TextSpan>[
            TextSpan(text: rating.toStringAsFixed(1), style: AppText.title),
            const TextSpan(text: '/10', style: AppText.caption),
          ],
        ),
      ),
    );
  }
}

/// Movie row used in the "All Movies" list and in search results.
class MovieListCard extends StatelessWidget {
  const MovieListCard({super.key, required this.movie, required this.onTap});

  final Movie movie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.m),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              MoviePoster(imageUrl: movie.posterUrl),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      movie.title,
                      style: AppText.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${movie.year} · ${movie.genreLabel}'.toUpperCase(),
                      style: AppText.overline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.s),
                    Text(
                      '${countText(movie.reviewCount, 'REVIEW', 'REVIEWS')} · '
                      '${countText(movie.debateCount, 'DEBATE', 'DEBATES')}',
                      style: AppText.overline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              MovieRatingBox(rating: movie.rating),
            ],
          ),
        ),
      ),
    );
  }
}

/// Poster tile used in the horizontally scrolling "Trending Now" row.
class TrendingMovieTile extends StatelessWidget {
  const TrendingMovieTile({
    super.key,
    required this.movie,
    required this.onTap,
    this.width = 116,
  });

  final Movie movie;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            MoviePoster(
              imageUrl: movie.posterUrl,
              width: width,
              height: width * 1.5,
            ),
            const SizedBox(height: AppSpacing.s),
            Text(
              movie.title,
              style: AppText.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              '★ ${movie.rating.toStringAsFixed(1)} · ${movie.year}',
              style: AppText.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown on Home when the movies are the offline copy saved on the phone.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, this.lastUpdated});

  final DateTime? lastUpdated;

  @override
  Widget build(BuildContext context) {
    String text = 'You are offline. Showing saved movies.';
    if (lastUpdated != null) {
      text += ' Last updated ${_formatTime(lastUpdated!)}.';
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(AppRadius.m),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.cloud_off_outlined,
            size: 20,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: AppSpacing.s),
          Expanded(child: Text(text, style: AppText.caption)),
        ],
      ),
    );
  }

  // For example "26/12 at 14:05".
  String _formatTime(DateTime time) {
    final String hour = time.hour.toString().padLeft(2, '0');
    final String minute = time.minute.toString().padLeft(2, '0');
    return '${time.day}/${time.month} at $hour:$minute';
  }
}
