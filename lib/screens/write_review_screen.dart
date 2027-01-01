import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/movie.dart';
import '../models/review.dart';
import '../providers/auth_provider.dart';
import '../services/draft_service.dart';
import '../services/review_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_styles.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/auth_components.dart';
import '../widgets/movie_widgets.dart';

/// Form for posting a new review, or editing your own one: a rating from 1 to
/// 10 and the review text.
///
/// Both fields show their errors under them. After a valid submission a
/// confirmation dialog is shown, and the screen closes with the new [Review].
///
/// What the user enters is saved on the phone as a draft, and filled in again
/// the next time the screen opens. Posting or discarding deletes the draft.
class WriteReviewScreen extends StatefulWidget {
  const WriteReviewScreen({
    super.key,
    required this.movie,
    this.existingReview,
  });

  static const int maxLength = 500;

  final Movie movie;
  final Review? existingReview;

  @override
  State<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends State<WriteReviewScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey<FormFieldState<int>> _ratingKey =
      GlobalKey<FormFieldState<int>>();
  final DraftService _drafts = DraftService();
  late final TextEditingController _textController = TextEditingController(
    text: widget.existingReview?.text ?? '',
  );

  late int? _rating = widget.existingReview?.rating;
  bool _saving = false;

  /// Errors are only shown after the first tap on "Post Review".
  bool _triedToSubmit = false;

  /// Drafts are saved per user, so there are none without a signed-in user.
  late final String? _userId = context.read<AuthProvider?>()?.currentUid;

  bool get _isEditing => widget.existingReview != null;

  bool get _hasChanges {
    final Review? old = widget.existingReview;
    if (old == null) {
      return _rating != null || _textController.text.trim().isNotEmpty;
    }
    return _rating != old.rating || _textController.text.trim() != old.text;
  }

  @override
  void initState() {
    super.initState();
    _restoreDraft();
  }

  Future<void> _restoreDraft() async {
    final String? userId = _userId;
    if (userId == null) return;

    final ReviewDraft? draft = await _drafts.loadDraft(
      userId: userId,
      movieId: widget.movie.id,
    );
    // Never replace something the user has already typed.
    if (draft == null || !mounted || _hasChanges) return;

    setState(() {
      _rating = draft.rating;
      _textController.text = draft.text;
    });
    _ratingKey.currentState?.didChange(draft.rating);
    // The draft can be the same as the review that is being edited.
    if (_hasChanges) _showMessage('Your unfinished review was restored.');
  }

  /// Called after every change. Without changes there is nothing to keep.
  Future<void> _saveDraft() async {
    final String? userId = _userId;
    if (userId == null) return;
    if (!_hasChanges) return _deleteDraft();

    await _drafts.saveDraft(
      userId: userId,
      movieId: widget.movie.id,
      draft: ReviewDraft(rating: _rating, text: _textController.text),
    );
  }

  Future<void> _deleteDraft() async {
    final String? userId = _userId;
    if (userId == null) return;
    await _drafts.deleteDraft(userId: userId, movieId: widget.movie.id);
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  String? _validateRating(int? value) {
    if (value == null) return 'Please select a rating from 1 to 10.';
    return null;
  }

  String? _validateText(String? value) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) return 'Please write your review.';
    return null;
  }

  Future<void> _submit() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _triedToSubmit = true);
    if (!_formKey.currentState!.validate()) return;

    final AuthProvider? auth = context.read<AuthProvider?>();
    final String? userId = auth?.currentUid;
    if (userId == null) {
      _showMessage('Please log in to write a review.');
      return;
    }

    final Review? old = widget.existingReview;
    final Review review = old == null
        ? Review(
            id: Review.docIdFor(movieId: widget.movie.id, userId: userId),
            movieId: widget.movie.id,
            movieTitle: widget.movie.title,
            userId: userId,
            username: auth?.currentHandle ?? 'unknown',
            rating: _rating!,
            text: _textController.text.trim(),
            createdAt: DateTime.now(),
          )
        : old.copyWith(
            rating: _rating,
            text: _textController.text.trim(),
            updatedAt: DateTime.now(),
          );

    setState(() => _saving = true);
    try {
      await ReviewService.of(context).saveReview(review);
    } on ReviewServiceException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage(e.message);
      return;
    }
    // Only after a successful save, so a failed one never loses the text.
    _deleteDraft();
    if (!mounted) return;
    setState(() => _saving = false);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.check_circle_outline,
          color: AppColors.red,
          size: 40,
        ),
        title: Text(old == null ? 'Review Posted!' : 'Review Updated!'),
        content: Text(
          old == null
              ? 'Your ${review.rating}/10 review for ${widget.movie.title} '
                  'has been posted.'
              : 'Your review for ${widget.movie.title} has been updated.',
          textAlign: TextAlign.center,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    Navigator.pop(context, review);
  }

  /// Whether the screen may close without asking. While a review is being
  /// saved there is nothing to discard: the draft stays until the save works.
  bool get _canLeave => _saving || !_hasChanges;

  // Asks before throwing away a half-written review.
  Future<void> _cancel() async {
    if (_canLeave) {
      Navigator.pop(context);
      return;
    }

    final bool? discard = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Discard review?'),
        content: const Text('Your rating and text will be lost.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep Writing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );

    if (discard != true || !mounted) return;
    _deleteDraft();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final Movie movie = widget.movie;

    // Also covers the phone's Back button and the back gesture.
    return PopScope<Object?>(
      canPop: _canLeave,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
            onPressed: _cancel,
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _isEditing ? 'Edit Your Review' : 'Write a Review',
                style: AppText.title,
              ),
              Text(
                movie.title,
                style: AppText.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        body: Form(
          key: _formKey,
          autovalidateMode: _triedToSubmit
              ? AutovalidateMode.always
              : AutovalidateMode.disabled,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.m),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: <Widget>[
              _MovieSummaryRow(movie: movie),
              const SizedBox(height: AppSpacing.m),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.l),

              // Field 1: rating from 1 to 10
              const AuthFieldHeader(
                label: 'Your Rating*',
                trailing: Text('*REQUIRED', style: AppText.overline),
              ),
              const SizedBox(height: AppSpacing.s),
              FormField<int>(
                key: _ratingKey,
                initialValue: _rating,
                validator: _validateRating,
                builder: (FormFieldState<int> field) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _RatingSelector(
                        selected: field.value,
                        hasError: field.hasError,
                        onSelected: (int value) {
                          field.didChange(value);
                          setState(() => _rating = value);
                          _saveDraft();
                        },
                      ),
                      const SizedBox(height: AppSpacing.s),
                      if (field.hasError)
                        Text(
                          field.errorText!,
                          style: AppText.caption
                              .copyWith(color: AppColors.error),
                        )
                      else
                        Text(
                          field.value == null
                              ? 'Tap a number to rate the movie.'
                              : 'Selected: ${field.value}/10 · '
                                  '${_ratingLabel(field.value!)}',
                          style: AppText.caption,
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.l),

              // Field 2: review text
              const AuthFieldHeader(
                label: 'Your Review*',
                trailing: Text('*REQUIRED', style: AppText.overline),
              ),
              const SizedBox(height: AppSpacing.s),
              TextFormField(
                controller: _textController,
                minLines: 5,
                maxLines: 8,
                maxLength: WriteReviewScreen.maxLength,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: AppText.body,
                decoration: const InputDecoration(
                  hintText: 'Share your thoughts about the movie...',
                  alignLabelWithHint: true,
                ),
                onChanged: (_) {
                  setState(() {});
                  _saveDraft();
                },
                validator: _validateText,
              ),
              const SizedBox(height: AppSpacing.l),

              ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(_isEditing ? 'Save Changes' : 'Post Review'),
                          const SizedBox(width: AppSpacing.s),
                          const Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
              ),
              const SizedBox(height: AppSpacing.s),
              OutlinedButton(
                onPressed: _cancel,
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
        bottomNavigationBar: const AppBottomNav(),
      ),
    );
  }
}

/// One word for the picked rating, shown under the rating boxes.
String _ratingLabel(int rating) {
  if (rating <= 2) return 'Terrible';
  if (rating <= 4) return 'Bad';
  if (rating <= 6) return 'Okay';
  if (rating <= 8) return 'Good';
  return 'Masterpiece';
}

/// Small poster with the title, year and genres of the movie being reviewed.
class _MovieSummaryRow extends StatelessWidget {
  const _MovieSummaryRow({required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        MoviePoster(imageUrl: movie.posterUrl, width: 48, height: 72),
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
            ],
          ),
        ),
      ],
    );
  }
}

/// The ten rating boxes. They sit in one row when there is enough width
/// and switch to two rows of five on small phones, so they never overflow.
class _RatingSelector extends StatelessWidget {
  const _RatingSelector({
    required this.selected,
    required this.hasError,
    required this.onSelected,
  });

  final int? selected;
  final bool hasError;
  final ValueChanged<int> onSelected;

  static const double _gap = 6;
  static const double _minBoxWidth = 30;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double oneRowBox = (width - _gap * 9) / 10;
        final int perRow = oneRowBox >= _minBoxWidth ? 10 : 5;
        final double boxWidth =
            ((width - _gap * (perRow - 1)) / perRow).floorToDouble();

        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: <Widget>[
            for (int value = 1; value <= 10; value++)
              _RatingBox(
                value: value,
                width: boxWidth,
                selected: value == selected,
                hasError: hasError,
                onTap: () => onSelected(value),
              ),
          ],
        );
      },
    );
  }
}

class _RatingBox extends StatelessWidget {
  const _RatingBox({
    required this.value,
    required this.width,
    required this.selected,
    required this.hasError,
    required this.onTap,
  });

  final int value;
  final double width;
  final bool selected;
  final bool hasError;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(AppRadius.s);
    Color borderColor = AppColors.border;
    if (hasError) borderColor = AppColors.error;
    if (selected) borderColor = AppColors.red;

    return Semantics(
      button: true,
      selected: selected,
      label: 'Rate $value out of 10',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.red : AppColors.surfaceLight,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(borderRadius: radius),
          child: SizedBox(
            width: width,
            height: 44,
            child: Center(
              child: Text(
                '$value',
                style: AppText.label.copyWith(fontSize: 15),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
