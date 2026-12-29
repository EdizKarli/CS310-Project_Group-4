import 'dart:async';

import 'package:cinedeb/services/review_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReviewService offline handling', () {
    test('transactional write times out with the offline message', () async {
      final ReviewService service = ReviewService(
        writeTimeout: const Duration(milliseconds: 20),
      );
      final Completer<void> neverCompletes = Completer<void>();

      await expectLater(
        () => service.runTransactionalWrite(
          'Could not save your review. Please try again.',
          () => neverCompletes.future,
        ),
        throwsA(
          isA<ReviewServiceException>().having(
            (ReviewServiceException e) => e.message,
            'message',
            ReviewService.offlineMessage,
          ),
        ),
      );
      expect(service.lastWriteQueued, isFalse);
    });

    test('transactional write maps unavailable FirebaseException to offline message', () async {
      final ReviewService service = ReviewService();

      await expectLater(
        () => service.runTransactionalWrite(
          'Fallback error',
          () => Future<void>.error(
            FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
          ),
        ),
        throwsA(
          isA<ReviewServiceException>().having(
            (ReviewServiceException e) => e.message,
            'message',
            ReviewService.offlineMessage,
          ),
        ),
      );

      await expectLater(
        () => service.runTransactionalWrite(
          'Fallback error',
          () => Future<void>.error(
            FirebaseException(
              plugin: 'cloud_firestore',
              code: 'permission-denied',
            ),
          ),
        ),
        throwsA(
          isA<ReviewServiceException>().having(
            (ReviewServiceException e) => e.message,
            'message',
            'Fallback error',
          ),
        ),
      );
    });

    test('queued write marks lastWriteQueued when server ack times out', () async {
      final ReviewService service = ReviewService(
        queuedWriteTimeout: const Duration(milliseconds: 20),
      );
      final Completer<void> neverCompletes = Completer<void>();

      await service.runQueuedWrite(
        'Could not post your counter review. Please try again.',
        () => neverCompletes.future,
      );

      expect(service.lastWriteQueued, isTrue);

      // A fast online write clears the queued flag again.
      await service.runQueuedWrite(
        'Could not post your counter review. Please try again.',
        () async {},
      );
      expect(service.lastWriteQueued, isFalse);
    });
  });
}
