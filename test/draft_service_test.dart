// Unit tests for DraftService, which keeps unfinished reviews on the phone.

import 'package:cinedeb/services/draft_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final DraftService service = DraftService();

  // Where the draft of user u1 for Inception is saved.
  const String savedKey = 'review_draft_inception_u1';

  Future<void> save(ReviewDraft draft) =>
      service.saveDraft(userId: 'u1', movieId: 'inception', draft: draft);

  Future<ReviewDraft?> load({
    String userId = 'u1',
    String movieId = 'inception',
  }) => service.loadDraft(userId: userId, movieId: movieId);

  // Every test starts with nothing saved on the phone.
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('Saving and restoring', () {
    test('a saved draft is restored with its rating and text', () async {
      const String text = 'Great "ending"!\nÇok iyi 🎬';
      await save(const ReviewDraft(rating: 8, text: text));

      // Read the saved values again, like after an app restart.
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.reload();

      final ReviewDraft? draft = await load();
      expect(draft, isNotNull);
      expect(draft!.rating, 8);
      expect(draft.text, text);
    });

    test('a draft can have only a rating or only text', () async {
      await save(const ReviewDraft(rating: 3));
      ReviewDraft? draft = await load();
      expect(draft!.rating, 3);
      expect(draft.text, isEmpty);

      await save(const ReviewDraft(text: 'No rating yet'));
      draft = await load();
      expect(draft!.rating, isNull);
      expect(draft.text, 'No rating yet');
    });

    test('drafts are separate for each user and movie', () async {
      await save(const ReviewDraft(rating: 8, text: 'Mine'));

      expect(await load(userId: 'u2'), isNull);
      expect(await load(movieId: 'parasite'), isNull);
      expect((await load())!.text, 'Mine');
    });

    test('a deleted draft is not restored', () async {
      await save(const ReviewDraft(rating: 8, text: 'Delete me'));
      await service.deleteDraft(userId: 'u1', movieId: 'inception');

      expect(await load(), isNull);
    });

    test('saving an empty draft deletes the old one', () async {
      await save(const ReviewDraft(rating: 8, text: 'Old text'));
      await save(const ReviewDraft(text: '   '));

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(savedKey), isFalse);
      expect(await load(), isNull);
    });
  });

  // No draft means that Write Review opens with an empty form.
  group('Missing or invalid saved data', () {
    test('there is no draft when nothing was saved', () async {
      expect(await load(), isNull);
    });

    const Map<String, Object> invalidData = <String, Object>{
      'text that is not JSON': 'not json',
      'JSON that is not a map': '[8, "text"]',
      'a map without a rating or text': '{}',
      'a rating and text of the wrong type': '{"rating":"8","text":5}',
      'a number instead of text': 42,
    };

    invalidData.forEach((String description, Object value) {
      test('$description gives no draft', () async {
        SharedPreferences.setMockInitialValues(
          <String, Object>{savedKey: value},
        );
        expect(await load(), isNull);
      });
    });

    for (final int rating in <int>[0, 11]) {
      test('a rating of $rating is dropped but the text is kept', () async {
        SharedPreferences.setMockInitialValues(
          <String, Object>{savedKey: '{"rating":$rating,"text":"Keep me"}'},
        );

        final ReviewDraft? draft = await load();
        expect(draft!.rating, isNull);
        expect(draft.text, 'Keep me');
      });
    }
  });
}
