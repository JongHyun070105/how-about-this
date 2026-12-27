import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:review_ai/core/utils/logger_service.dart';

/// 앱의 데이터를 파일로 안전하게 저장하고 불러오는 서비스
class PersistentStorageService {
  // 캐시 사용 여부를 제어하는 플래그 (테스트 및 벤치마크 목적)
  static bool cacheEnabled = true;

  // 캐싱된 문서 디렉토리 경로
  static String? _cachedLocalPath;

  // 메모리 데이터 캐시 (파일명 -> JSON 데이터 맵)
  static final Map<String, Map<String, dynamic>> _memoryCache = {};

  // 파일별 쓰기 직렬화 큐 (동시 쓰기로 인한 파일 손상/갱신 유실 방지)
  static final Map<String, Future<void>> _fileLocks = {};

  @visibleForTesting
  static void resetCacheForTesting() {
    _cachedLocalPath = null;
    _memoryCache.clear();
  }

  Future<T> _runSerialized<T>(String fileName, Future<T> Function() action) {
    final previous = _fileLocks[fileName] ?? Future<void>.value();
    final future = previous.then((_) => action());
    final tail = future.then<void>((_) {}, onError: (_) {});
    _fileLocks[fileName] = tail;
    tail.whenComplete(() {
      if (identical(_fileLocks[fileName], tail)) {
        _fileLocks.remove(fileName);
      }
    });
    return future;
  }

  Future<String> get _localPath async {
    if (cacheEnabled && _cachedLocalPath != null) {
      return _cachedLocalPath!;
    }
    final directory = await getApplicationDocumentsDirectory();
    if (cacheEnabled) {
      _cachedLocalPath = directory.path;
    }
    return directory.path;
  }

  Future<File> _getLocalFile(String fileName) async {
    final path = await _localPath;
    return File('$path/$fileName');
  }

  /// 파일에서 데이터를 읽어 Map 형태로 반환
  Future<Map<String, dynamic>> _readData(
    String fileName, {
    bool throwOnError = false,
  }) async {
    if (cacheEnabled && _memoryCache.containsKey(fileName)) {
      return _memoryCache[fileName]!;
    }
    try {
      final file = await _getLocalFile(fileName);
      if (!await file.exists()) {
        if (cacheEnabled) {
          _memoryCache[fileName] = {};
        }
        return {}; // 파일이 없으면 빈 맵 반환
      }
      final contents = await file.readAsString();
      if (contents.isEmpty) {
        if (cacheEnabled) {
          _memoryCache[fileName] = {};
        }
        return {};
      }
      final decoded = json.decode(contents);
      if (decoded is! Map<String, dynamic>) {
        if (throwOnError) {
          throw FormatException(
            'Persistent file is not a JSON object: $fileName',
          );
        }
        if (cacheEnabled) {
          _memoryCache[fileName] = {};
        }
        return {};
      }
      if (cacheEnabled) {
        _memoryCache[fileName] = decoded;
      }
      return decoded;
    } catch (e, stack) {
      // 일시적 I/O 오류로 메모리 캐시를 빈 맵으로 오염시키지 않음
      LoggerService.e('Failed to read persistent file: $fileName', e, stack);
      if (throwOnError) rethrow;
      return {};
    }
  }

  /// 데이터를 Map 형태로 파일에 안전하게(원자적으로) 저장
  Future<void> _writeData(String fileName, Map<String, dynamic> data) async {
    File? tempFile;
    try {
      final file = await _getLocalFile(fileName);
      final encoded = json.encode(data);
      tempFile = File('${file.path}.tmp');
      await tempFile.writeAsString(encoded, flush: true);
      await tempFile.rename(file.path);
      if (cacheEnabled) {
        _memoryCache[fileName] = Map<String, dynamic>.from(data);
      }
    } catch (e, stack) {
      LoggerService.e('Failed to write persistent file: $fileName', e, stack);
      if (tempFile != null) {
        try {
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (_) {}
      }
    }
  }

  /// 특정 키에 해당하는 값을 파일에서 가져오기
  Future<T?> getValue<T>(
    String fileName,
    String key, {
    bool throwOnError = false,
  }) async {
    final Map<String, dynamic> data;
    if (cacheEnabled &&
        _memoryCache.containsKey(fileName) &&
        !_fileLocks.containsKey(fileName)) {
      data = _memoryCache[fileName]!;
    } else {
      data = await _runSerialized(
        fileName,
        () => _readData(fileName, throwOnError: throwOnError),
      );
    }
    final value = data[key];
    return value is T ? value : null;
  }

  /// 특정 키와 값을 파일에 저장하기
  Future<void> setValue<T>(String fileName, String key, T value) {
    return _runSerialized(fileName, () async {
      final data = Map<String, dynamic>.from(
        await _readData(fileName, throwOnError: true),
      );
      data[key] = value;
      await _writeData(fileName, data);
    });
  }

  /// 여러 키-값 쌍을 한 번의 파일 쓰기로 일괄 저장하기
  Future<void> setValues(String fileName, Map<String, dynamic> updates) {
    if (updates.isEmpty) return Future<void>.value();
    return _runSerialized(fileName, () async {
      final data = Map<String, dynamic>.from(
        await _readData(fileName, throwOnError: true),
      );
      data.addAll(updates);
      await _writeData(fileName, data);
    });
  }

  /// 파일에서 특정 키를 삭제하기
  Future<void> removeValue(String fileName, String key) {
    return _runSerialized(fileName, () async {
      final data = Map<String, dynamic>.from(
        await _readData(fileName, throwOnError: true),
      );
      if (data.containsKey(key)) {
        data.remove(key);
        await _writeData(fileName, data);
      }
    });
  }

  /// 파일 전체를 삭제하기
  Future<void> clearFile(String fileName) {
    return _runSerialized(fileName, () async {
      if (cacheEnabled) {
        _memoryCache.remove(fileName);
      }
      try {
        final file = await _getLocalFile(fileName);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        // 파일 삭제 실패
      }
    });
  }
}
