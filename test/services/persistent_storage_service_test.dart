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
  });
}
