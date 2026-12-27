import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/services/persistent_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late PersistentStorageService storage;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('persistent_storage_test_');
    PersistentStorageService.resetCacheForTesting();
    PersistentStorageService.cacheEnabled = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall methodCall) async {
            if (methodCall.method == 'getApplicationDocumentsDirectory') {
              return tempDir.path;
            }
            return null;
          },
        );
    storage = PersistentStorageService();
  });

  tearDown(() async {
    PersistentStorageService.resetCacheForTesting();
    PersistentStorageService.cacheEnabled = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('PersistentStorageService 동시성 및 원자적 저장 검증', () {
    test(
      '동시 setValue 및 setValues 호출 시 모든 키가 유실 없이 저장되고 .tmp 파일이 남지 않는다',
      () async {
        const fileName = 'concurrent_prefs.json';

        await Future.wait([
          for (int i = 0; i < 10; i++) storage.setValue(fileName, 'key_$i', i),
          storage.setValues(fileName, {'batch_a': 'alpha', 'batch_b': 'beta'}),
        ]);

        for (int i = 0; i < 10; i++) {
          expect(await storage.getValue<int>(fileName, 'key_$i'), i);
        }
        expect(await storage.getValue<String>(fileName, 'batch_a'), 'alpha');
        expect(await storage.getValue<String>(fileName, 'batch_b'), 'beta');

        final tmpFile = File('${tempDir.path}/$fileName.tmp');
        expect(await tmpFile.exists(), isFalse);
      },
    );

    test('removeValue와 clearFile이 안전하게 키와 파일을 제거한다', () async {
      const fileName = 'cleanup_prefs.json';
      await storage.setValues(fileName, {'keep': 1, 'drop': 2});

      await storage.removeValue(fileName, 'drop');
      expect(await storage.getValue<int>(fileName, 'keep'), 1);
      expect(await storage.getValue<int>(fileName, 'drop'), isNull);

      await storage.clearFile(fileName);
      expect(await storage.getValue<int>(fileName, 'keep'), isNull);
      expect(await File('${tempDir.path}/$fileName').exists(), isFalse);
    });

    test('캐시 활성화 시 읽기 캐시, 무효화, 타입 불일치, 빈 setValues가 정상 동작한다', () async {
      PersistentStorageService.cacheEnabled = true;
      const fileName = 'cached_prefs.json';

      await storage.setValues(fileName, {});
      expect(await File('${tempDir.path}/$fileName').exists(), isFalse);

      await storage.setValues(fileName, {'count': 42, 'name': '김치찌개'});
      expect(await storage.getValue<int>(fileName, 'count'), 42);
      expect(await storage.getValue<String>(fileName, 'count'), isNull);
      expect(await storage.getValue<String>(fileName, 'name'), '김치찌개');

      await storage.removeValue(fileName, 'name');
      expect(await storage.getValue<String>(fileName, 'name'), isNull);

      await storage.clearFile(fileName);
      expect(await storage.getValue<int>(fileName, 'count'), isNull);
    });

    test('손상된 JSON 읽기 실패 시 메모리 캐시를 빈 맵으로 오염시키지 않는다', () async {
      PersistentStorageService.cacheEnabled = true;
      const fileName = 'corrupt_recovery.json';
      final file = File('${tempDir.path}/$fileName');

      await file.writeAsString('{invalid-json');
      expect(await storage.getValue<int>(fileName, 'saved'), isNull);

      // 파일이 정상 복구되면 오염되지 않은 캐시 덕분에 디스크에서 다시 읽어야 함
      await file.writeAsString('{"saved": 99}');
      expect(await storage.getValue<int>(fileName, 'saved'), 99);

      // Map이 아닌 JSON 배열도 크래시 없이 빈 값으로 처리
      await storage.clearFile(fileName);
      await file.writeAsString('[1, 2, 3]');
      expect(await storage.getValue<int>(fileName, 'saved'), isNull);
    });

    test(
      '기존 파일 읽기/디코딩 실패 시 setValue/setValues/removeValue는 파일을 덮어쓰지 않고 중단한다',
      () async {
        PersistentStorageService.cacheEnabled = true;
        const fileName = 'unreadable_guard.json';
        final file = File('${tempDir.path}/$fileName');
        await file.writeAsString('{corrupted');

        await expectLater(
          storage.setValue(fileName, 'single_key', 1),
          throwsA(isA<FormatException>()),
        );
        await expectLater(
          storage.setValues(fileName, {'single_key': 1}),
          throwsA(isA<FormatException>()),
        );
        await expectLater(
          storage.removeValue(fileName, 'single_key'),
          throwsA(isA<FormatException>()),
        );

        // 원본 파일 내용이 단일 키로 덮어씌워지지 않고 보존되어야 함
        expect(await file.readAsString(), '{corrupted');

        // throwOnError: true로 getValue 호출 시 예외를 전파해야 함
        await expectLater(
          storage.getValue<int>(fileName, 'single_key', throwOnError: true),
          throwsA(isA<FormatException>()),
        );
      },
    );
  });
}
