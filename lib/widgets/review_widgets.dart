import 'package:material_ui/material_ui.dart';

import '../services/review_service.dart';
import '../utils/app_colors.dart';
import '../utils/app_styles.dart';

/// Runs a [ReviewService] write and shows either [successMessage], an offline
/// queued notice, or an error SnackBar.
Future<void> runReviewWrite(
  BuildContext context,
  Future<void> Function(ReviewService service) action, {
  String? successMessage,
}) async {
  final ReviewService service = ReviewService.of(context);
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  try {
    await action(service);
    if (!context.mounted) return;
    final String? message = service.lastWriteQueued
        ? ReviewService.queuedOfflineMessage
        : successMessage;
    if (message != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  } on ReviewServiceException catch (e) {
    if (!context.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.message)));
  }
}

Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

String formatDate(DateTime d) {
  final String day = d.day.toString().padLeft(2, '0');
  final String month = d.month.toString().padLeft(2, '0');
  return '$day/$month/${d.year}';
}

class RatingBadge extends StatelessWidget {
  const RatingBadge({super.key, required this.rating});

  final int rating;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.redSoft,
        borderRadius: BorderRadius.circular(AppRadius.l),
      ),
      child: Text('★ $rating/10', style: AppText.label),
    );
  }
}

class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.outlined = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    Color background = AppColors.surfaceLight;
    if (selected) background = AppColors.red;
    if (outlined) background = Colors.transparent;

    final Color foreground = outlined ? AppColors.red : AppColors.white;

    return Material(
      color: background,
      shape: StadiumBorder(
        side: outlined ? const BorderSide(color: AppColors.red) : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: AppText.label.copyWith(color: foreground),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AuthorRow extends StatelessWidget {
  const AuthorRow({
    super.key,
    required this.username,
    required this.date,
    this.trailing,
  });

  final String username;
  final DateTime date;

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        CircleAvatar(
          radius: 18,
          backgroundColor: AppColors.surfaceLight,
          child: Text(
            username.isEmpty ? '?' : username[0].toUpperCase(),
            style: AppText.label,
          ),
        ),
        const SizedBox(width: AppSpacing.s),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(username, style: AppText.label),
              Text(formatDate(date), style: AppText.caption),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Opens the shared bottom sheet for writing a counter-review against [username].
Future<void> showChallengeSheet(
  BuildContext context, {
  required String username,
  required ValueChanged<String> onSubmit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    builder: (BuildContext _) => ChallengeSheet(
      username: username,
      onSubmit: onSubmit,
    ),
  );
}

/// Shared bottom-sheet form for challenging a review with a counter-review.
class ChallengeSheet extends StatefulWidget {
  const ChallengeSheet({
    super.key,
    required this.username,
    required this.onSubmit,
  });

  static const int maxLength = 500;

  final String username;
  final ValueChanged<String> onSubmit;

  @override
  State<ChallengeSheet> createState() => _ChallengeSheetState();
}

class _ChallengeSheetState extends State<ChallengeSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _controller = TextEditingController();
  bool _triedToSubmit = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _triedToSubmit = true);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final String text = _controller.text.trim();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    widget.onSubmit(text);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.m,
        right: AppSpacing.m,
        top: AppSpacing.m,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.m,
      ),
      child: Form(
        key: _formKey,
        autovalidateMode: _triedToSubmit
            ? AutovalidateMode.always
            : AutovalidateMode.disabled,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Challenge ${widget.username}', style: AppText.title),
            const SizedBox(height: AppSpacing.m),
            TextFormField(
              controller: _controller,
              autofocus: true,
              maxLines: 4,
              maxLength: ChallengeSheet.maxLength,
              decoration: const InputDecoration(
                hintText: 'Write your counter review...',
              ),
              validator: (String? value) {
                final String text = value?.trim() ?? '';
                if (text.isEmpty) {
                  return 'Please write your counter review.';
                }
                if (text.length > ChallengeSheet.maxLength) {
                  return 'Counter review must be at most '
                      '${ChallengeSheet.maxLength} characters.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.m),
            ElevatedButton(
              onPressed: _submit,
              child: const Text('Post Counter Review'),
            ),
          ],
        ),
      ),
    );
  }
}
