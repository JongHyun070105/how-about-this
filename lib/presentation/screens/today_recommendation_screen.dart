import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:review_ai/core/splash_helper.dart';
import 'package:review_ai/core/utils/logger_service.dart';

import 'package:review_ai/data/models/food_recommendation.dart';
import 'package:review_ai/data/models/location_models.dart';
import 'package:review_ai/presentation/providers/app_providers.dart';
import 'package:review_ai/presentation/providers/food_providers.dart';
import 'package:review_ai/presentation/providers/location_providers.dart';
import 'package:review_ai/presentation/viewmodels/today_recommendation_viewmodel.dart';
import 'package:review_ai/presentation/widgets/common/app_dialogs.dart';
import 'package:review_ai/presentation/widgets/history/dialogs/food_recommendation_dialog.dart';
import 'package:review_ai/presentation/widgets/today_recommendation/today_recommendation_appbar.dart';
import 'package:review_ai/presentation/widgets/today_recommendation/today_recommendation_body.dart';
import 'package:review_ai/services/app_update_service.dart';
import 'package:review_ai/services/recommendation_service.dart';
import 'package:review_ai/services/user_preference_service.dart';
import 'package:review_ai/presentation/viewmodels/weather_viewmodel.dart';
import 'package:review_ai/utils/responsive.dart';

class TodayRecommendationScreen extends ConsumerStatefulWidget {
  const TodayRecommendationScreen({super.key});

  @override
  ConsumerState<TodayRecommendationScreen> createState() =>
      _TodayRecommendationScreenState();
}

class _TodayRecommendationScreenState
    extends ConsumerState<TodayRecommendationScreen> {
  final List<String> _loadingMessages = [
    '음식 추천 중...',
    '맛있는 메뉴 찾는 중...',
    'AI가 고민 중...',
    '오늘의 메뉴를 골라볼게요...',
  ];
  int _currentMessageIndex = 0;
  Timer? _messageRotationTimer;

  static bool _hasCheckedUpdate = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_requestPermissionsIfNeeded());
      _checkForUpdateOnce();
    });
  }

  Future<void> _requestPermissionsIfNeeded() async {
    if (!mounted) return;
    try {
      final locationService = ref.read(locationServiceProvider);
      final currentStatus = await locationService.checkLocationPermission();
      if (currentStatus == LocationPermissionStatus.whileInUse ||
          currentStatus == LocationPermissionStatus.always) {
        return;
      }
      final status = await locationService.requestLocationPermission();
      if (mounted &&
          (status == LocationPermissionStatus.whileInUse ||
              status == LocationPermissionStatus.always)) {
        ref.invalidate(weatherViewModelProvider);
      }
    } catch (error, stackTrace) {
      LoggerService.e('Location permission request failed', error, stackTrace);
    }
  }

  void _checkForUpdateOnce() {
    if (_hasCheckedUpdate || !mounted) return;
    _hasCheckedUpdate = true;
    unawaited(() async {
      try {
        final appUpdateService = AppUpdateService();
        if (Platform.isAndroid) {
          await appUpdateService.checkForInAppUpdate();
        } else if (Platform.isIOS) {
          final latestVersion = await appUpdateService.isUpdateAvailable();
          if (latestVersion != null && mounted) {
            showAppDialog(
              context,
              title: '업데이트 알림',
              message: '새로운 버전(v$latestVersion)이 출시되었습니다.',
              confirmButtonText: '업데이트',
              onConfirm: () => SplashHelper.launchStoreUrl(),
            );
          }
        }
      } catch (e) {
        LoggerService.e('Update check error: $e');
      }
    }());
  }

  @override
  void dispose() {
    _messageRotationTimer?.cancel();
    super.dispose();
  }

  void _startLoadingMessageRotation() {
    _currentMessageIndex = 0;
    _messageRotationTimer?.cancel();
    _messageRotationTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (mounted) {
        setState(() {
          _currentMessageIndex =
              (_currentMessageIndex + 1) % _loadingMessages.length;
        });
      }
    });
  }

  void _stopLoadingMessageRotation() {
    _messageRotationTimer?.cancel();
    _messageRotationTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    final responsive = Responsive(context);
    final isLoading = ref.watch(todayRecommendationViewModelProvider);
    final textTheme = Theme.of(context).textTheme;
    final weatherState = ref.watch(weatherViewModelProvider);
    final weatherInfo = weatherState.value;

    return Stack(
      children: [
        Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: const TodayRecommendationAppBar(),
          body: TodayRecommendationBody(
            weatherMessage: weatherInfo?.message ?? '',
            currentWeather: weatherInfo?.condition,
            onShowRecommendationDialog: _showRecommendationDialog,
            onStartLoadingRotation: _startLoadingMessageRotation,
            onStopLoadingRotation: _stopLoadingMessageRotation,
          ),
        ),
        if (isLoading && !_isDialogFlowActive)
          _buildLoadingOverlay(responsive, textTheme),
      ],
    );
  }

  Widget _buildLoadingOverlay(Responsive responsive, TextTheme textTheme) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ModalBarrier(
          dismissible: false,
          color: Colors.black.withValues(alpha: 0.6),
        ),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: responsive.iconSize() * 2,
                height: responsive.iconSize() * 2,
                child: Semantics(
                  label: '음식 추천 중',
                  child: const CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    strokeWidth: 4,
                  ),
                ),
              ),
              SizedBox(height: responsive.verticalSpacing()),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, animation) =>
                    FadeTransition(opacity: animation, child: child),
                child: Semantics(
                  liveRegion: true,
                  label: '상태: ${_loadingMessages[_currentMessageIndex]}',
                  child: Text(
                    _loadingMessages[_currentMessageIndex],
                    key: ValueKey<int>(_currentMessageIndex),
                    style: textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'SCDream',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  bool _isDialogFlowActive = false;

  Future<void> _showRecommendationDialog(
    BuildContext _, {
    required String category,
    required List<FoodRecommendation> foods,
    required Color color,
  }) async {
    if (_isDialogFlowActive) return;
    _stopLoadingMessageRotation();
    if (mounted) {
      setState(() => _isDialogFlowActive = true);
    } else {
      _isDialogFlowActive = true;
    }
    try {
      var keepOpening = true;
      while (keepOpening && mounted) {
        final history = await UserPreferenceService.getFoodSelectionHistory();
        final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
        final recentFoods = history
            .where((s) => s.selectedAt.isAfter(sevenDaysAgo))
            .map((s) => s.foodName)
            .toSet()
            .toList();

        final analysis = await UserPreferenceService.analyzeUserPreferences();
        if (!mounted) return;

        final weatherState = ref.read(weatherViewModelProvider);
        final resultTuple = RecommendationService.pickSmartFood(
          foods,
          recentFoods,
          analysis,
          weather: weatherState.value?.condition,
        );

        ref.read(selectedFoodProvider.notifier).state = resultTuple.food;

        final result = await showGeneralDialog<dynamic>(
          context: context,
          barrierDismissible: true,
          barrierLabel: MaterialLocalizations.of(
            context,
          ).modalBarrierDismissLabel,
          barrierColor: Colors.black54,
          transitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (dialogContext, animation, secondaryAnimation) =>
              FoodRecommendationDialog(
                category: category,
                recommended: resultTuple.food,
                foods: foods,
                color: color,
                reason: resultTuple.reason,
              ),
          transitionBuilder:
              (dialogContext, animation, secondaryAnimation, child) {
                final offsetAnimation =
                    Tween<Offset>(
                      begin: const Offset(0, -0.3),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutBack,
                      ),
                    );
                return SlideTransition(position: offsetAnimation, child: child);
              },
        );

        if (!mounted) return;
        keepOpening = await _handleDialogResult(result);
      }
    } catch (e, stack) {
      LoggerService.e('추천 다이얼로그 표시 중 오류 발생', e, stack);
      if (mounted) {
        showAppDialog(
          context,
          title: '오류',
          message: '추천을 표시하는 중 문제가 발생했습니다. 다시 시도해주세요.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDialogFlowActive = false);
      } else {
        _isDialogFlowActive = false;
      }
    }
  }

  Future<bool> _handleDialogResult(dynamic result) async {
    if (!mounted) return false;
    if (result == 'search') return false;

    if (result == true) {
      final usageTrackingService = ref.read(usageTrackingServiceProvider);
      final hasReachedLimit = await usageTrackingService
          .hasReachedTotalRecommendationLimit();

      if (!mounted) return false;
      if (hasReachedLimit) {
        showAppDialog(
          context,
          title: '일일 추천 한도 초과',
          message: '오늘의 음식 추천 한도에 도달했습니다. 내일 다시 이용해주세요!',
        );
        return false;
      }

      final incremented = await usageTrackingService
          .incrementTotalRecommendationCount();
      if (!mounted) return false;
      if (!incremented) {
        showAppDialog(
          context,
          title: '일일 추천 한도 초과',
          message: '오늘의 음식 추천 한도에 도달했습니다. 내일 다시 이용해주세요!',
        );
        return false;
      }
      return true;
    } else {
      await _showReviewPromptIfNeeded();
      return false;
    }
  }

  Future<void> _showReviewPromptIfNeeded() async {
    if (!mounted) return;
    final usageTrackingService = ref.read(usageTrackingServiceProvider);
    final currentCount = await usageTrackingService
        .getTotalRecommendationCount();
    if (_shouldShowReviewPrompt(currentCount) && mounted) {
      showAppDialog(
        context,
        title: '리뷰 작성 팁!',
        message:
            '추천된 음식이 마음에 드셨나요? 드신 후, 상단의 리뷰 작성 버튼을 눌러 AI를 활용해서 리뷰를 작성해보세요!',
      );
    }
  }

  bool _shouldShowReviewPrompt(int count) =>
      count == 1 || count == 10 || count == 20 || count == 40;
}
