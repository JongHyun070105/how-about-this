import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/services/persistent_storage_service.dart';
import 'package:review_ai/utils/network_utils.dart';

class _DelayedStorageService extends PersistentStorageService {
  final Completer<void> loadGate = Completer<void>();
  List<dynamic>? storedHistory;
  bool clearCalled = false;
  bool failGets = false;
  int setCallCount = 0;

  @override
  Future<T?> getValue<T>(
    String fileName,
    String key, {
    bool throwOnError = false,
  }) async {
    await loadGate.future;
    if (failGets) {
      if (throwOnError) {
        throw const FileSystemException('Transient read failure');
      }
      return null;
    }
    return storedHistory as T?;
  }

  @override
  Future<void> setValue<T>(String fileName, String key, T value) async {
    setCallCount++;
    storedHistory = value as List<dynamic>;
  }

  @override
  Future<void> clearFile(String fileName) async {
    clearCalled = true;
    storedHistory = null;
  }
}

ReviewHistoryEntry _entry(String foodName, {DateTime? createdAt}) {
  return ReviewHistoryEntry(
    foodName: foodName,
    category: '한식',
    deliveryRating: 5,
    tasteRating: 5,
    portionRating: 5,
    priceRating: 5,
    reviewStyle: '간결하게',
    generatedReviews: ['맛있어요'],
    createdAt: createdAt ?? DateTime.now(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReviewHistoryNotifier 안전성 및 레이스 컨디션 방지', () {
    test('초기 로드 완료 전에 addReview를 호출해도 기존 히스토리를 유실하지 않는다', () async {
      final storage = _DelayedStorageService()
        ..storedHistory = [
          _entry(
            '김치찌개',
            createdAt: DateTime.now().subtract(const Duration(hours: 2)),
          ).toJson(),
        ];
      final notifier = ReviewHistoryNotifier(storageService: storage);

      final addFuture = notifier.addReview(_entry('비빔밥'));
      storage.loadGate.complete();
      await addFuture;

      expect(notifier.state.map((e) => e.foodName).toList(), ['김치찌개', '비빔밥']);
      expect(storage.storedHistory?.length, 2);

      final targetTime = notifier.state.first.createdAt;
      await notifier.deleteReview(targetTime);
      expect(notifier.state.map((e) => e.foodName).toList(), ['비빔밥']);

      await notifier.clearHistory();
      expect(notifier.state, isEmpty);
      expect(storage.clearCalled, isTrue);
      notifier.dispose();
    });

    test('시계가 뒤로 밀린 미래 타임스탬프는 중복으로 오판하지 않는다', () async {
      final storage = _DelayedStorageService()
        ..storedHistory = [
          _entry(
            '비빔밥',
            createdAt: DateTime.now().add(const Duration(minutes: 10)),
          ).toJson(),
        ];
      storage.loadGate.complete();
      final notifier = ReviewHistoryNotifier(storageService: storage);

      await notifier.addReview(_entry('비빔밥'));
      expect(notifier.state.length, 2);
      notifier.dispose();
    });

    test('로드 도중 dispose 되어도 StateError가 발생하지 않는다', () async {
      final storage = _DelayedStorageService()
        ..storedHistory = [_entry('라면').toJson()];
      final notifier = ReviewHistoryNotifier(storageService: storage);

      notifier.dispose();
      storage.loadGate.complete();
      await Future<void>.delayed(Duration.zero);

      expect(notifier.mounted, isFalse);
    });
  });

  group('NetworkUtils.isOfflineConnectivity', () {
    test('비어 있거나 모든 인터페이스가 none일 때만 오프라인으로 판단한다', () {
      expect(NetworkUtils.isOfflineConnectivity(const []), isTrue);
      expect(
        NetworkUtils.isOfflineConnectivity(const [ConnectivityResult.none]),
        isTrue,
      );
      expect(
        NetworkUtils.isOfflineConnectivity(const [
          ConnectivityResult.wifi,
          ConnectivityResult.none,
        ]),
        isFalse,
      );
    });
  });

  group('PersistentStorageService.setValues', () {
    test('여러 키를 한 번의 파일 쓰기로 저장한다', () async {
      final tempDir = await Directory.systemTemp.createTemp('reviewai_batch_');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => tempDir.path);
      addTearDown(() async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final service = PersistentStorageService();
      await service.setValues('batch_test.json', {'a': 1, 'b': 'two'});
      expect(await service.getValue<int>('batch_test.json', 'a'), 1);
      expect(await service.getValue<String>('batch_test.json', 'b'), 'two');
      // 타입 불일치 시 TypeError 대신 null 반환
      expect(await service.getValue<int>('batch_test.json', 'b'), isNull);
      await service.clearFile('batch_test.json');
    });
  });

  group('ReviewHistoryNotifier 동시 삭제 직렬화', () {
    test('동시에 두 항목을 삭제해도 먼저 삭제된 항목이 복원되지 않는다', () async {
      final storage = _DelayedStorageService();
      final t1 = DateTime(2026, 12, 16, 10, 0);
      final t2 = DateTime(2026, 12, 16, 11, 0);
      final t3 = DateTime(2026, 12, 16, 12, 0);
      storage.storedHistory = [
        ReviewHistoryEntry(
          foodName: '김치찌개',
          category: '한식',
          deliveryRating: 5,
          tasteRating: 5,
          portionRating: 5,
          priceRating: 5,
          reviewStyle: '재미있게',
          generatedReviews: const ['맛있어요 1'],
          createdAt: t1,
        ).toJson(),
        ReviewHistoryEntry(
          foodName: '초밥',
          category: '일식',
          deliveryRating: 5,
          tasteRating: 5,
          portionRating: 5,
          priceRating: 5,
          reviewStyle: '재미있게',
          generatedReviews: const ['맛있어요 2'],
          createdAt: t2,
        ).toJson(),
        ReviewHistoryEntry(
          foodName: '피자',
          category: '양식',
          deliveryRating: 5,
          tasteRating: 5,
          portionRating: 5,
          priceRating: 5,
          reviewStyle: '재미있게',
          generatedReviews: const ['맛있어요 3'],
          createdAt: t3,
        ).toJson(),
      ];

      final notifier = ReviewHistoryNotifier(storageService: storage);
      storage.loadGate.complete();
      await notifier.loadHistory();
      expect(notifier.state.length, 3);

      await Future.wait([notifier.deleteReview(t1), notifier.deleteReview(t2)]);

      expect(notifier.state.map((e) => e.foodName).toList(), ['피자']);
      notifier.dispose();
    });

    test('로드/추가/삭제/초기화 시 onHistoryUpdated 콜백이 최신 히스토리로 동기화된다', () async {
      final storage = _DelayedStorageService();
      final syncedCounts = <int>[];
      final notifier = ReviewHistoryNotifier(
        storageService: storage,
        onHistoryUpdated: (entries) async {
          syncedCounts.add(entries.length);
        },
      );

      storage.loadGate.complete();
      await notifier.initialized;
      await Future<void>.delayed(Duration.zero);
      expect(syncedCounts, [0]);

      final createdAt = DateTime(2026, 12, 22, 12, 0);
      await notifier.addReview(
        ReviewHistoryEntry(
          foodName: '김치찌개',
          category: '한식',
          deliveryRating: 5,
          tasteRating: 5,
          portionRating: 5,
          priceRating: 5,
          reviewStyle: '재미있게',
          generatedReviews: const ['맛있어요'],
          createdAt: createdAt,
        ),
      );
      await notifier.deleteReview(createdAt);
      await notifier.clearHistory();
      await Future<void>.delayed(Duration.zero);

      expect(syncedCounts, [0, 1, 0, 0]);
      notifier.dispose();
    });

    test(
      '초기 로드 실패 후 addReview/deleteReview 호출 시 기존 디스크 데이터를 덮어쓰지 않고 복구 후 반영한다',
      () async {
        final existingTime = DateTime(2026, 12, 20, 12, 0);
        final storage = _DelayedStorageService()
          ..storedHistory = [_entry('김치찌개', createdAt: existingTime).toJson()]
          ..failGets = true;
        storage.loadGate.complete();

        final notifier = ReviewHistoryNotifier(storageService: storage);
        await notifier.initialized;
        expect(notifier.state, isEmpty);

        // 여전히 읽기가 실패하는 동안 addReview / deleteReview는 디스크를 덮어쓰지 않아야 함
        await notifier.addReview(_entry('비빔밥'));
        await notifier.deleteReview(existingTime);
        expect(storage.setCallCount, 0);
        expect(storage.storedHistory?.length, 1);

        // 읽기 복구 후 addReview 호출 시 기존 히스토리를 먼저 복원하고 새 항목을 추가해야 함
        storage.failGets = false;
        await notifier.addReview(_entry('비빔밥'));
        expect(storage.setCallCount, 1);
        expect(notifier.state.map((e) => e.foodName).toList(), ['김치찌개', '비빔밥']);
        expect(storage.storedHistory?.length, 2);
        notifier.dispose();
      },
    );
  });
}
