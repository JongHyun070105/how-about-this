import 'package:flutter/foundation.dart';
import 'package:review_ai/services/persistent_storage_service.dart';
import 'package:review_ai/services/server_time_service.dart';
import 'package:review_ai/services/remote_config_service.dart';
import 'package:review_ai/core/utils/logger_service.dart';

class UsageTrackingService {
  final RemoteConfigService _remoteConfigService;
  final PersistentStorageService _storageService;

  @visibleForTesting
  static Future<DateTime> Function()? mockGetCurrentDate;

  @visibleForTesting
  static DateTime Function()? mockFallbackNow;

  // 메모리 캐시 변수
  int? _cachedReviewCount;
  int? _cachedTotalRecommendationCount;
  String? _cachedLastResetDate;
  int? _cachedLastAccessTimestamp;

  UsageTrackingService(
    this._remoteConfigService, {
    PersistentStorageService? storageService,
  }) : _storageService = storageService ?? PersistentStorageService();
  static const String _usageDataFile = 'usage_data.json';

  static const String _lastResetDateKey = 'last_reset_date';
  static const String _reviewCountKey = 'review_count';
  static const String _totalRecommendationCountKey =
      'total_recommendation_count';
  static const String _lastAccessTimestampKey = 'last_access_timestamp';

  /// 세션 내 날짜 체크 캐싱 (동일 날짜 내에서 반복 서버 시간 조회를 방지)
  String? _lastCheckedDate;

  /// 동시 읽기/증가/리셋 간 레이스 방지 직렬화 큐
  Future<void>? _operationQueue;

  Future<T> _runLocked<T>(Future<T> Function() action) {
    final previous = _operationQueue;
    final future = previous == null ? action() : previous.then((_) => action());
    final tail = future.then<void>((_) {}, onError: (_) {});
    _operationQueue = tail;
    tail.whenComplete(() {
      if (identical(_operationQueue, tail)) {
        _operationQueue = null;
      }
    });
    return future;
  }

  int get _maxReviewsPerDay => _remoteConfigService.maxDailyAiReviews;
  int get _maxTotalRecommendationsPerDay =>
      _remoteConfigService.maxDailyRecommendations;

  Future<void> _ensureCached() async {
    if (_cachedReviewCount != null &&
        _cachedTotalRecommendationCount != null &&
        _cachedLastResetDate != null &&
        _cachedLastAccessTimestamp != null) {
      return;
    }

    _cachedReviewCount =
        await _storageService.getValue<int>(_usageDataFile, _reviewCountKey) ??
        0;

    _cachedTotalRecommendationCount =
        await _storageService.getValue<int>(
          _usageDataFile,
          _totalRecommendationCountKey,
        ) ??
        0;

    _cachedLastResetDate =
        await _storageService.getValue<String>(
          _usageDataFile,
          _lastResetDateKey,
        ) ??
        '';

    _cachedLastAccessTimestamp =
        await _storageService.getValue<int>(
          _usageDataFile,
          _lastAccessTimestampKey,
        ) ??
        0;
  }

  /// 사용량 카운터를 초기화합니다 (서버 시간 기준).
  Future<void> _resetCountsIfNewDay() async {
    try {
      await _ensureCached();

      // 서버 시간 가져오기
      final ({DateTime date, bool isFallback}) dateResult =
          mockGetCurrentDate != null
          ? (date: await mockGetCurrentDate!(), isFallback: false)
          : await ServerTimeService.getCurrentDateResult();
      final serverDate = dateResult.date;
      final isFallback = dateResult.isFallback;
      final serverDateStr = serverDate.toIso8601String().substring(0, 10);
      final serverTimestamp = serverDate.millisecondsSinceEpoch;

      // 신뢰할 수 있는 서버 시간인 경우에만 세션 캐시 단축 경로 사용
      if (!isFallback && _lastCheckedDate == serverDateStr) {
        return;
      }

      final lastAccessTimestamp = _cachedLastAccessTimestamp;
      final lastResetDateStr = _cachedLastResetDate;

      if (lastAccessTimestamp != null &&
          lastAccessTimestamp > 0 &&
          serverTimestamp < lastAccessTimestamp) {
        final diff = lastAccessTimestamp - serverTimestamp;
        LoggerService.d(
          'Time manipulation detected! Last access was ${diff}ms in the future',
        );
        // 시간이 과거로 이동한 경우 카운터를 초기화하거나 마지막 접근 시각을 되돌리지 않음
        return;
      }

      if (lastResetDateStr != null &&
          lastResetDateStr.isNotEmpty &&
          serverDateStr.compareTo(lastResetDateStr) <= 0) {
        // 같은 날이거나 과거 날짜이면 초기화하지 않음, 캐시 업데이트 후 리턴
        if (!isFallback &&
            (lastAccessTimestamp == null ||
                serverTimestamp > lastAccessTimestamp)) {
          await _storageService.setValue(
            _usageDataFile,
            _lastAccessTimestampKey,
            serverTimestamp,
          );
          _cachedLastAccessTimestamp = serverTimestamp;
        }
        if (!isFallback && serverDateStr == lastResetDateStr) {
          _lastCheckedDate = serverDateStr;
        }
        return;
      }

      // 오프라인/폴백 로컬 시계로는 이미 한도에 도달한 사용량을 임의로 초기화하거나
      // 기존 last_access_timestamp를 미래 시각으로 오염시키지 않음
      final isQuotaExhausted =
          (_cachedReviewCount ?? 0) >= _maxReviewsPerDay ||
          (_cachedTotalRecommendationCount ?? 0) >=
              _maxTotalRecommendationsPerDay;
      if (isFallback &&
          lastResetDateStr != null &&
          lastResetDateStr.isNotEmpty &&
          isQuotaExhausted) {
        LoggerService.w(
          'Skipping exhausted daily quota reset while using fallback local clock',
        );
        return;
      }

      // 새 날이거나 첫 실행이면 모든 카운트 초기화 (디스크 저장 성공 이후에만 메모리 캐시 갱신)
      final shouldUpdateAccessTs =
          !isFallback || (lastAccessTimestamp ?? 0) == 0;
      final updates = <String, dynamic>{
        _reviewCountKey: 0,
        _totalRecommendationCountKey: 0,
        _lastResetDateKey: serverDateStr,
        if (shouldUpdateAccessTs) _lastAccessTimestampKey: serverTimestamp,
      };

      await _storageService.setValues(_usageDataFile, updates);

      _cachedReviewCount = 0;
      _cachedTotalRecommendationCount = 0;
      _cachedLastResetDate = serverDateStr;
      if (shouldUpdateAccessTs) {
        _cachedLastAccessTimestamp = serverTimestamp;
      }
      if (!isFallback) {
        _lastCheckedDate = serverDateStr;
      }

      LoggerService.d(
        'Usage counts reset for new day: ${serverDate.toIso8601String()}',
      );
    } catch (e) {
      LoggerService.e('Error in _resetCountsIfNewDay: $e');
      // 에러 발생 시 로컬 시간(KST)으로 안전 폴백 (실패한 mockGetCurrentDate 재호출 금지)
      try {
        final koreaNow =
            mockFallbackNow?.call() ??
            DateTime.now().toUtc().add(const Duration(hours: 9));
        final fallbackDate = DateTime.utc(
          koreaNow.year,
          koreaNow.month,
          koreaNow.day,
        );
        final nowDateStr = fallbackDate.toIso8601String().substring(0, 10);
        final nowTimestamp = fallbackDate.millisecondsSinceEpoch;

        await _ensureCached();
        final lastAccessTimestamp = _cachedLastAccessTimestamp;
        if (lastAccessTimestamp != null &&
            lastAccessTimestamp > 0 &&
            nowTimestamp < lastAccessTimestamp) {
          return;
        }
        final lastResetDateStr = _cachedLastResetDate;

        if (lastResetDateStr != null &&
            lastResetDateStr.isNotEmpty &&
            nowDateStr.compareTo(lastResetDateStr) <= 0) {
          return;
        }

        final isQuotaExhausted =
            (_cachedReviewCount ?? 0) >= _maxReviewsPerDay ||
            (_cachedTotalRecommendationCount ?? 0) >=
                _maxTotalRecommendationsPerDay;
        if (lastResetDateStr != null &&
            lastResetDateStr.isNotEmpty &&
            isQuotaExhausted) {
          return;
        }

        final shouldInitAccessTs = (lastAccessTimestamp ?? 0) == 0;
        final updates = <String, dynamic>{
          _reviewCountKey: 0,
          _totalRecommendationCountKey: 0,
          _lastResetDateKey: nowDateStr,
          if (shouldInitAccessTs) _lastAccessTimestampKey: nowTimestamp,
        };

        await _storageService.setValues(_usageDataFile, updates);

        _cachedReviewCount = 0;
        _cachedTotalRecommendationCount = 0;
        _cachedLastResetDate = nowDateStr;
        if (shouldInitAccessTs) {
          _cachedLastAccessTimestamp = nowTimestamp;
        }
      } catch (fallbackError) {
        LoggerService.e(
          'Error in _resetCountsIfNewDay fallback: $fallbackError',
        );
      }
    }
  }

  /// 리뷰 생성 횟수를 증가시키고 제한을 확인합니다.
  Future<bool> incrementReviewCount() => _runLocked(() async {
    await _resetCountsIfNewDay();
    final int currentCount = _cachedReviewCount ?? 0;

    if (currentCount < _maxReviewsPerDay) {
      final nextCount = currentCount + 1;
      await _storageService.setValue(
        _usageDataFile,
        _reviewCountKey,
        nextCount,
      );
      _cachedReviewCount = nextCount;
      return true;
    }
    return false;
  });

  /// 총 추천 사용 횟수를 증가시키고 제한을 확인합니다.
  Future<bool> incrementTotalRecommendationCount() => _runLocked(() async {
    await _resetCountsIfNewDay();
    final int currentCount = _cachedTotalRecommendationCount ?? 0;

    if (currentCount < _maxTotalRecommendationsPerDay) {
      final nextCount = currentCount + 1;
      await _storageService.setValue(
        _usageDataFile,
        _totalRecommendationCountKey,
        nextCount,
      );
      _cachedTotalRecommendationCount = nextCount;
      return true;
    }
    return false;
  });

  Future<int> _getReviewCountUnlocked() async {
    await _resetCountsIfNewDay();
    return _cachedReviewCount ?? 0;
  }

  Future<int> _getTotalRecommendationCountUnlocked() async {
    await _resetCountsIfNewDay();
    return _cachedTotalRecommendationCount ?? 0;
  }

  /// 현재 리뷰 생성 횟수를 가져옵니다.
  Future<int> getReviewCount() => _runLocked(_getReviewCountUnlocked);

  /// 총 추천 사용 횟수를 가져옵니다.
  Future<int> getTotalRecommendationCount() =>
      _runLocked(_getTotalRecommendationCountUnlocked);

  /// 남은 추천 사용 가능 횟수를 반환합니다.
  Future<int> getRemainingRecommendationCount() => _runLocked(() async {
    final used = await _getTotalRecommendationCountUnlocked();
    return (_maxTotalRecommendationsPerDay - used).clamp(
      0,
      _maxTotalRecommendationsPerDay,
    );
  });

  /// 남은 총 추천 사용 가능 횟수를 반환합니다.
  /// [getRemainingRecommendationCount]와 동일한 기능입니다.
  Future<int> getRemainingTotalRecommendationCount() {
    return getRemainingRecommendationCount();
  }

  /// 남은 리뷰 생성 가능 횟수를 반환합니다.
  Future<int> getRemainingReviewCount() => _runLocked(() async {
    final used = await _getReviewCountUnlocked();
    return (_maxReviewsPerDay - used).clamp(0, _maxReviewsPerDay);
  });

  /// 리뷰 생성 제한에 도달했는지 확인합니다.
  Future<bool> hasReachedReviewLimit() => _runLocked(() async {
    return await _getReviewCountUnlocked() >= _maxReviewsPerDay;
  });

  /// 총 추천 사용 제한에 도달했는지 확인합니다.
  Future<bool> hasReachedTotalRecommendationLimit() => _runLocked(() async {
    return await _getTotalRecommendationCountUnlocked() >=
        _maxTotalRecommendationsPerDay;
  });

  /// 모든 사용량 카운트를 강제로 초기화합니다 (테스트 또는 디버그용).
  Future<void> forceResetAllCounts() => _runLocked(() async {
    _lastCheckedDate = null;
    clearCache();
    await _storageService.clearFile(_usageDataFile);
  });

  /// 캐시 초기화 (테스트 및 초기화 용도)
  void clearCache() {
    _lastCheckedDate = null;
    _cachedReviewCount = null;
    _cachedTotalRecommendationCount = null;
    _cachedLastResetDate = null;
    _cachedLastAccessTimestamp = null;
  }
}
