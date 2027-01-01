import 'package:cinedeb/screens/reviews_screen.dart';
import 'package:cinedeb/services/review_service.dart';
import 'package:cinedeb/utils/app_theme.dart';
import 'package:cinedeb/widgets/review_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_data.dart';

class _OfflineQueuedReviewService extends FakeReviewService {
  @override
  bool get lastWriteQueued => true;
}

void main() {
  void setScreenSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('ChallengeSheet rejects empty text and limits input to 500 chars', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester);
    String? submitted;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => ElevatedButton(
              onPressed: () => showChallengeSheet(
                context,
                username: 'username01',
                onSubmit: (String text) => submitted = text,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Empty submission shows an inline error and keeps the sheet open.
    await tester.tap(find.text('Post Counter Review'));
    await tester.pump();
    expect(find.text('Please write your counter review.'), findsOneWidget);
    expect(submitted, isNull);

    // Whitespace-only input is also rejected.
    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.text('Post Counter Review'));
    await tester.pump();
    expect(find.text('Please write your counter review.'), findsOneWidget);
    expect(submitted, isNull);

    // Text longer than 500 characters is truncated at 500.
    await tester.enterText(find.byType(TextFormField), 'a' * 550);
    await tester.pump();
    expect(find.text('500/500'), findsOneWidget);

    await tester.tap(find.text('Post Counter Review'));
    await tester.pumpAndSettle();
    expect(submitted, 'a' * 500);
    expect(find.text('Post Counter Review'), findsNothing);
  });

  testWidgets('ReviewsScreen shows offline queued notice for likes and challenges', (
    WidgetTester tester,
  ) async {
    setScreenSize(tester);
    final _OfflineQueuedReviewService service = _OfflineQueuedReviewService();

    await tester.pumpWidget(
      withProviders(
        MaterialApp(
          theme: AppTheme.dark,
          home: const ReviewsScreen(
            movieId: 'inception',
            movieTitle: 'Inception',
          ),
        ),
        reviewService: service,
        signedInAs: testUser,
      ),
    );
    await tester.pump();

    // Liking while offline queues the reaction and informs the user.
    await tester.tap(find.text('Like 12'));
    await tester.pump();
    expect(find.text(ReviewService.queuedOfflineMessage), findsOneWidget);
    expect(service.writes, contains('like inception_u1'));

    // Posting a counter-review while offline queues it without a retry error.
    await tester.tap(find.text('Challenge').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Good point, however...');
    await tester.tap(find.text('Post Counter Review'));
    await tester.pumpAndSettle();

    expect(find.text(ReviewService.queuedOfflineMessage), findsOneWidget);
    expect(
      service.writes.any((String entry) => entry.startsWith('counter on ')),
      isTrue,
    );
  });
}
