import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:review_ai/core/utils/logger_service.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:review_ai/presentation/providers/review_state.dart';
import 'package:review_ai/services/notification_service.dart';
import 'package:review_ai/services/persistent_storage_service.dart';

// 리뷰 기록 항목을 위한 데이터 모델
class ReviewHistoryEntry {
  final String foodName;
  final String? restaurantName;
  final String? imagePath; // 이미지 파일 경로
  final String category;
  final double deliveryRating;
  final double tasteRating;
  final double portionRating;
  final double priceRating;
  final String reviewStyle;
  final String? emphasis;
  final List<String> generatedReviews;
  final DateTime createdAt;

  ReviewHistoryEntry({
    required this.foodName,
    this.restaurantName,
    this.imagePath,
    required this.category,
    required this.deliveryRating,
    required this.tasteRating,
    required this.portionRating,
    required this.priceRating,
    required this.reviewStyle,
    this.emphasis,
    required this.generatedReviews,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'foodName': foodName,
    'restaurantName': restaurantName,
    'imagePath': imagePath,
    'category': category,
    'deliveryRating': deliveryRating,
    'tasteRating': tasteRating,
    'portionRating': portionRating,
    'priceRating': priceRating,
    'reviewStyle': reviewStyle,
    'emphasis': emphasis,
    'generatedReviews': generatedReviews,
    'createdAt': createdAt.toIso8601String(),
  };

  factory ReviewHistoryEntry.fromJson(Map<String, dynamic> json) {
    return ReviewHistoryEntry(
      foodName: json['foodName'] ?? '',
      restaurantName: json['restaurantName'] as String?,
      imagePath: json['imagePath'] as String?,
      category: json['category'] ?? '기타',
      deliveryRating: (json['deliveryRating'] as num?)?.toDouble() ?? 0.0,
      tasteRating: (json['tasteRating'] as num?)?.toDouble() ?? 0.0,
      portionRating: (json['portionRating'] as num?)?.toDouble() ?? 0.0,
      priceRating: (json['priceRating'] as num?)?.toDouble() ?? 0.0,
      reviewStyle: json['reviewStyle'] ?? '일반',
      emphasis: json['emphasis'] as String?,
      generatedReviews: List<String>.from(json['generatedReviews'] ?? []),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
    );
  }
}

class ReviewNotifier extends StateNotifier<ReviewState> {
  ReviewNotifier() : super(const ReviewState());

  void setImage(File? image) {
    state = state.copyWith(image: image, clearImage: image == null);
  }

  void setFoodName(String foodName) {
    state = state.copyWith(foodName: foodName);
  }

  void setRestaurantName(String restaurantName) {
    state = state.copyWith(restaurantName: restaurantName);
  }

  void setCategory(String category) {
    state = state.copyWith(category: category);
  }

  void setEmphasis(String emphasis) {
    state = state.copyWith(emphasis: emphasis);
  }

  void setDeliveryRating(double rating) {
    state = state.copyWith(deliveryRating: rating);
  }

  void setTasteRating(double rating) {
    state = state.copyWith(tasteRating: rating);
  }

  void setPortionRating(double rating) {
    state = state.copyWith(portionRating: rating);
  }

  void setPriceRating(double rating) {
    state = state.copyWith(priceRating: rating);
  }

  void setSelectedReviewStyle(String style) {
    state = state.copyWith(selectedReviewStyle: style);
  }

  void setLoading(bool isLoading) {
    state = state.copyWith(isLoading: isLoading);
  }

  void setGeneratedReviews(List<String> reviews) {
    state = state.copyWith(generatedReviews: reviews);
  }

  void reset() {
    state = const ReviewState();
  }
}

final reviewProvider = StateNotifierProvider<ReviewNotifier, ReviewState>((
  ref,
) {
  return ReviewNotifier();
});

final reviewStylesProvider = Provider<List<String>>(
  (ref) => ['재미있게', '전문가처럼', '간결하게', 'SNS 스타일', '감성적으로'],
);

class ReviewHistoryNotifier extends StateNotifier<List<ReviewHistoryEntry>> {
  final PersistentStorageService _storageService;
  final Future<void> Function(List<ReviewHistoryEntry>)? _onHistoryUpdated;
  static const String _historyFile = 'review_history.json';
  Future<void> _operationQueue = Future<void>.value();
  late final Future<void> _initialLoad;
  bool _loadFailed = false;

  ReviewHistoryNotifier({
    PersistentStorageService? storageService,
    Future<void> Function(List<ReviewHistoryEntry>)? onHistoryUpdated,
  }) : _storageService = storageService ?? PersistentStorageService(),
       _onHistoryUpdated = onHistoryUpdated,
       super([]) {
    _initialLoad = loadHistory();
  }

  /// 최초 디스크 로드가 완료될 때 완료되는 Future
  Future<void> get initialized => _initialLoad;

  void _syncHistorySideEffects(List<ReviewHistoryEntry> entries) {
    final callback = _onHistoryUpdated;
    if (callback == null) return;
    unawaited(
      callback(entries).catchError((Object e) {
        LoggerService.e('Review history side-effect sync failed: $e');
      }),
    );
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final future = _operationQueue.then((_) => action());
    _operationQueue = future.then<void>((_) {}, onError: (_) {});
    return future;
  }

  Future<bool> _loadHistoryUnlocked() async {
    try {
      LoggerService.d('📂 리뷰 히스토리 로드 시작');
      final historyJson = await _storageService.getValue<List<dynamic>>(
        _historyFile,
        'history',
        throwOnError: true,
      );
      if (!mounted) return false;
      _loadFailed = false;
      if (historyJson == null) {
        LoggerService.d('📂 리뷰 히스토리 없음 (처음 실행 또는 삭제됨)');
        state = [];
        _syncHistorySideEffects(state);
        return true;
      }

      final List<ReviewHistoryEntry> entries = [];
      for (final data in historyJson) {
        try {
          if (data is Map<String, dynamic>) {
            entries.add(ReviewHistoryEntry.fromJson(data));
          }
        } catch (itemError) {
          LoggerService.w('손상된 리뷰 엔트리 건너뜀: $itemError');
        }
      }
      LoggerService.i('📂 리뷰 히스토리 로드 완료: ${entries.length}개');
      state = entries;
      _syncHistorySideEffects(entries);
      return true;
    } catch (e, st) {
      _loadFailed = true;
      LoggerService.e('리뷰 히스토리 로드 오류 (데이터 보존): $e', e, st);
      return false;
    }
  }

  Future<void> loadHistory() => _enqueue(() async {
    await _loadHistoryUnlocked();
  });

  Future<void> addReview(ReviewHistoryEntry newEntry) => _enqueue(() async {
    try {
      if (!mounted) return;
      if (_loadFailed) {
        final recovered = await _loadHistoryUnlocked();
        if (!recovered || !mounted) {
          LoggerService.w('리뷰 히스토리 복구 실패로 저장을 중단합니다 (기존 데이터 보존)');
          return;
        }
      }
      final List<ReviewHistoryEntry> currentHistory = [...state];

      final bool isDuplicate = currentHistory.any((entry) {
        final timeDiff = newEntry.createdAt.difference(entry.createdAt).abs();
        return timeDiff <= const Duration(minutes: 1) &&
            entry.foodName == newEntry.foodName &&
            listEquals(entry.generatedReviews, newEntry.generatedReviews);
      });

      if (!isDuplicate) {
        currentHistory.add(newEntry);
        if (currentHistory.length > 50) {
          currentHistory.removeAt(0);
        }

        final historyJson = currentHistory
            .map((entry) => entry.toJson())
            .toList();
        await _storageService.setValue(_historyFile, 'history', historyJson);
        LoggerService.i(
          '💾 리뷰 저장 완료: ${newEntry.foodName} (총 ${currentHistory.length}개)',
        );
        if (mounted) {
          state = currentHistory;
          _syncHistorySideEffects(currentHistory);
        }
      } else {
        LoggerService.d('중복 리뷰 감지, 저장하지 않음');
      }
    } catch (e) {
      LoggerService.e('리뷰 저장 오류: $e');
    }
  });

  Future<void> deleteReview(DateTime createdAt) => _enqueue(() async {
    try {
      if (!mounted) return;
      if (_loadFailed) {
        final recovered = await _loadHistoryUnlocked();
        if (!recovered || !mounted) {
          LoggerService.w('리뷰 히스토리 복구 실패로 삭제를 중단합니다 (기존 데이터 보존)');
          return;
        }
      }
      final List<ReviewHistoryEntry> currentHistory = [...state];
      currentHistory.removeWhere((entry) => entry.createdAt == createdAt);

      final historyJson = currentHistory
          .map((entry) => entry.toJson())
          .toList();
      await _storageService.setValue(_historyFile, 'history', historyJson);
      if (mounted) {
        state = currentHistory;
        _syncHistorySideEffects(currentHistory);
      }
    } catch (e) {
      LoggerService.e('Error deleting review from history: $e');
    }
  });

  Future<void> clearHistory() => _enqueue(() async {
    try {
      await _storageService.clearFile(_historyFile);
      _loadFailed = false;
      if (mounted) {
        state = [];
        _syncHistorySideEffects(state);
      }
    } catch (e) {
      LoggerService.e('Error clearing review history: $e');
    }
  });
}

final reviewHistoryProvider =
    StateNotifierProvider<ReviewHistoryNotifier, List<ReviewHistoryEntry>>(
      (ref) => ReviewHistoryNotifier(
        onHistoryUpdated: (history) =>
            NotificationService().updatePersonalizedMessages(history),
      ),
    );
