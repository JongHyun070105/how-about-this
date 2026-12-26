import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:review_ai/presentation/providers/app_providers.dart';
import 'package:review_ai/core/exceptions.dart';
import 'package:review_ai/data/models/food_category.dart';
import 'package:review_ai/data/models/food_recommendation.dart';
import 'package:review_ai/presentation/providers/food_providers.dart';
import 'package:review_ai/presentation/widgets/common/app_dialogs.dart';
import 'package:review_ai/services/user_preference_service.dart';
import 'package:review_ai/presentation/providers/dependency_injection.dart';
import 'package:review_ai/core/utils/logger_service.dart';
import 'package:review_ai/utils/network_utils.dart';

class TodayRecommendationViewModel extends StateNotifier<bool> {
  final Ref _ref;

  TodayRecommendationViewModel(this._ref) : super(false);

  /// 카테고리(예: 한식, 일식 등) 선택 시 AI 음식 추천을 요청합니다.
  /// 다중 클릭으로 인한 중복 API 호출을 state(bool: isLoading)로 방어합니다.
  Future<void> handleCategoryTap(
    BuildContext context,
    FoodCategory category,
    FutureOr<void> Function(
      BuildContext, {
      required String category,
      required List<FoodRecommendation> foods,
      required Color color,
    })
    showDialogFn,
  ) async {
    if (state) return;

    state = true;

    try {
      final connected = await NetworkUtils.checkInternetConnectivity();
      if (!context.mounted || !mounted) return;
      if (!connected) {
        showAppDialog(
          context,
          title: '네트워크 오류',
          message: '인터넷 연결을 확인해주세요.',
          isError: true,
        );
        return;
      }

      final usageTrackingService = _ref.read(usageTrackingServiceProvider);
      final reachedLimit = await usageTrackingService
          .hasReachedTotalRecommendationLimit();
      if (!context.mounted || !mounted) return;
      if (reachedLimit) {
        final limit = _ref
            .read(remoteConfigServiceProvider)
            .maxDailyRecommendations;
        _showInfoDialog(context, '음식 추천은 하루 $limit회까지만 이용 가능합니다.');
        return;
      }

      _updateSelectedCategory(category);
      final foods = await _getFoodRecommendations(category);
      if (!context.mounted || !mounted) return;

      if (foods.isNotEmpty) {
        final incremented = await usageTrackingService
            .incrementTotalRecommendationCount();
        if (!context.mounted || !mounted) return;
        if (!incremented) {
          final limit = _ref
              .read(remoteConfigServiceProvider)
              .maxDailyRecommendations;
          _showInfoDialog(context, '음식 추천은 하루 $limit회까지만 이용 가능합니다.');
          return;
        }

        await showDialogFn(
          context,
          category: category.name,
          foods: foods,
          color: category.color,
        );

        if (!context.mounted || !mounted) return;
        // 추천 다이얼로그가 닫힌 뒤 인앱 리뷰 요청 로직 트리거
        await _ref.read(appReviewServiceProvider).onRecommendationReceived();
      } else {
        _showInfoDialog(context, '추천을 불러오지 못했습니다.');
      }
    } catch (e) {
      if (context.mounted) {
        _handleError(context, e);
      }
    } finally {
      if (mounted) {
        state = false;
      }
    }
  }

  void _updateSelectedCategory(FoodCategory category) {
    _ref.read(selectedCategoryProvider.notifier).state = category.name;
    _ref.read(selectedFoodProvider.notifier).state = null;
  }

  /// 카테고리에 맞는 음식을 AI로부터 받아옵니다.
  /// 최근 7일 동안 사용자가 먹은 기록(로컬 DB)을 함께 전송해, 추천 결과가 중복되지 않도록 유도합니다.
  /// (데이터 캐싱 전략이나 세부 비즈니스 로직은 Repository 영역에서 분리하여 처리)
  Future<List<FoodRecommendation>> _getFoodRecommendations(
    FoodCategory category,
  ) async {
    // 최근 7일간 먹은 음식 가져오기 (히스토리에서 필터링)
    final history = await UserPreferenceService.getFoodSelectionHistory();
    final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
    final recentFoods = history
        .where((s) => s.selectedAt.isAfter(sevenDaysAgo))
        .map((s) => s.foodName)
        .toSet()
        .toList();

    // UseCase 활용 (캐싱은 Repository 구현체 내부에서 담당)
    final getRecommendationsUseCase = _ref.read(
      getRecommendationsUseCaseProvider,
    );
    final domainFoods = await getRecommendationsUseCase(
      category: category.name,
      recentFoods: recentFoods,
    );

    // Entity를 Presentation용 Model로 변환
    return domainFoods
        .map((f) => FoodRecommendation(name: f.name, imageUrl: f.imageUrl))
        .toList();
  }

  void _showInfoDialog(BuildContext context, String message) {
    showAppDialog(context, title: '알림', message: message);
  }

  void _handleError(BuildContext context, dynamic error) {
    if (!context.mounted) return;

    final errorString = error.toString().toLowerCase();
    LoggerService.e('음식 추천 오류 발생', error);

    String userMessage;
    if (error is NetworkException ||
        errorString.contains('socketexception') ||
        errorString.contains('timeoutexception') ||
        errorString.contains('handshakeexception')) {
      userMessage = '네트워크 연결이 불안정합니다. 인터넷 상태를 확인 후 다시 시도해주세요.';
    } else {
      userMessage = '알 수 없는 오류가 발생했습니다. 잠시 후 다시 시도해주세요.';
    }

    showAppDialog(context, title: '오류', message: userMessage, isError: true);
  }
}

final todayRecommendationViewModelProvider =
    StateNotifierProvider<TodayRecommendationViewModel, bool>((ref) {
      return TodayRecommendationViewModel(ref);
    });
