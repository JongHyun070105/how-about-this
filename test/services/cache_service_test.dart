import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/services/cache_service.dart';

void main() {
  late Directory tempDir;
  late CacheService cacheService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('cache_service_test_');
    cacheService = CacheService();
    cacheService.mockGetTempDir = () async => tempDir;
    cacheService.mockEmptyImageCache = () async {};
  });

  tearDown(() async {
    cacheService.mockGetTempDir = null;
    cacheService.mockEmptyImageCache = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('CacheService', () {
    test(
      'calculates total cache size recursively and formats MB strings',
      () async {
        final nestedDir = await Directory('${tempDir.path}/nested').create();
        final fileA = File('${tempDir.path}/a.bin');
        final fileB = File('${nestedDir.path}/b.bin');
        await fileA.writeAsBytes(List<int>.filled(1024, 1));
        await fileB.writeAsBytes(List<int>.filled(2048, 2));

        final size = await cacheService.calculateTotalCacheSize();
        expect(size, 3072);
        expect(cacheService.formatBytesToMB(0), '0 MB');
        expect(cacheService.formatBytesToMB(3072), '< 0.1 MB');
        expect(cacheService.formatBytesToMB(2 * 1024 * 1024), '2.0 MB');
      },
    );

    test(
      'still clears temp directory files when image cache cleanup throws',
      () async {
        final file = File('${tempDir.path}/temp_image.jpg');
        await file.writeAsBytes(List<int>.filled(512, 7));
        cacheService.mockEmptyImageCache = () async {
          throw Exception('image cache locked');
        };

        await cacheService.clearAllCache();

        expect(await file.exists(), isFalse);
        expect(await cacheService.calculateTotalCacheSize(), 0);
      },
    );
  });
}
