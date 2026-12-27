import 'dart:async';
import 'package:flutter/material.dart';
import 'package:review_ai/core/utils/logger_service.dart';
import 'package:review_ai/data/models/food_recommendation.dart';
import 'package:review_ai/presentation/screens/restaurant_search_screen.dart';
import 'package:review_ai/presentation/widgets/common/app_dialogs.dart';
import 'package:review_ai/services/user_preference_service.dart';

/// 음식 추천 다이얼로그 — 좋아요/다른걸로/근처음식점 버튼
class RecommendationDialogButtons extends StatefulWidget {
  final FoodRecommendation recommended;
  final String category;

  const RecommendationDialogButtons({
    super.key,
    required this.recommended,
    required this.category,
  });

  @override
  State<RecommendationDialogButtons> createState() =>
      _RecommendationDialogButtonsState();
}

class _RecommendationDialogButtonsState
    extends State<RecommendationDialogButtons> {
  bool _isSubmitting = false;

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final sw = screenSize.width;
    final sh = screenSize.height;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _dialogButton(
                context: context,
                icon: Icons.thumb_up,
                label: '좋아요!',
                color: Colors.green.shade800,
                sw: sw,
                sh: sh,
                onPressed: _isSubmitting ? null : _onLikedAndSearch,
              ),
            ),
            SizedBox(width: sw * 0.02),
            Expanded(
              child: _dialogButton(
                context: context,
                icon: Icons.thumb_down,
                label: '다른 걸로',
                color: Colors.grey.shade700,
                sw: sw,
                sh: sh,
                onPressed: _isSubmitting ? null : _onDisliked,
              ),
            ),
          ],
        ),
        SizedBox(height: sh * 0.015),
      ],
    );
  }

  Future<void> _onDisliked() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await UserPreferenceService.recordFoodSelection(
        foodName: widget.recommended.name,
        category: widget.category,
        liked: false,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e, stack) {
      LoggerService.e('Failed to record disliked food selection', e, stack);
      if (mounted) {
        setState(() => _isSubmitting = false);
        showAppDialog(
          context,
          title: '오류',
          message: '선택을 저장하지 못했습니다. 잠시 후 다시 시도해주세요.',
          isError: true,
        );
      }
    }
  }

  Future<void> _onLikedAndSearch() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await UserPreferenceService.recordFoodSelection(
        foodName: widget.recommended.name,
        category: widget.category,
        liked: true,
      );
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator.pop('search');
      unawaited(
        navigator.push(
          MaterialPageRoute(
            builder: (_) => RestaurantSearchScreen(
              foodName: widget.recommended.name,
              category: widget.category,
            ),
          ),
        ),
      );
    } catch (e, stack) {
      LoggerService.e('Failed to record liked food selection', e, stack);
      if (mounted) {
        setState(() => _isSubmitting = false);
        showAppDialog(
          context,
          title: '오류',
          message: '선택을 저장하지 못했습니다. 잠시 후 다시 시도해주세요.',
          isError: true,
        );
      }
    }
  }

  Widget _dialogButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color color,
    Color? foreground,
    required double sw,
    required double sh,
    required VoidCallback? onPressed,
  }) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: sw * 0.04),
      label: Text(label, style: const TextStyle(fontFamily: 'Do Hyeon')),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: foreground ?? Colors.white,
        padding: EdgeInsets.symmetric(
          horizontal: sw * 0.02,
          vertical: sh * 0.015,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(sw * 0.025),
        ),
      ),
    );
  }
}

/// 룰렛 텍스트 디스플레이 위젯
class RouletteDisplay extends StatelessWidget {
  final Color color;
  final String displayText;
  final bool isSpinning;
  final Animation<double> scaleAnimation;

  const RouletteDisplay({
    super.key,
    required this.color,
    required this.displayText,
    required this.isSpinning,
    required this.scaleAnimation,
  });

  @override
  Widget build(BuildContext context) {
    final sw = MediaQuery.of(context).size.width;
    final sh = MediaQuery.of(context).size.height;
    final secondaryColor = Color.lerp(color, Colors.white, 0.35)!;
    final textColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black87;

    return Container(
      width: double.infinity,
      height: sh * 0.1875,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, secondaryColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: color.withAlpha((255 * 0.3).round()),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Center(
        child: AnimatedBuilder(
          animation: scaleAnimation,
          builder: (context, child) => Transform.scale(
            scale: isSpinning ? 1.0 : scaleAnimation.value,
            child: child,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              displayText,
              style: TextStyle(
                fontFamily: 'Do Hyeon',
                fontSize: isSpinning
                    ? sw * 0.06
                    : (displayText.length > 15 ? sw * 0.065 : sw * 0.08),
                fontWeight: FontWeight.bold,
                color: isSpinning
                    ? textColor.withValues(alpha: 0.8)
                    : textColor,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

/// 추천 이유 텍스트
class RecommendationReason extends StatelessWidget {
  final String reason;

  const RecommendationReason({super.key, required this.reason});

  @override
  Widget build(BuildContext context) {
    final sw = MediaQuery.of(context).size.width;

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: (sw * 0.15).clamp(48.0, 80.0)),
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: sw * 0.02, vertical: 4),
          child: Text(
            reason,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Do Hyeon',
              fontSize: (sw * 0.04).clamp(13.0, 20.0),
              color: Theme.of(context).textTheme.bodyMedium?.color,
            ),
          ),
        ),
      ),
    );
  }
}
