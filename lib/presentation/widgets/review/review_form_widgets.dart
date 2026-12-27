import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:review_ai/config/app_constants.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/utils/responsive.dart';
import 'package:review_ai/presentation/widgets/review/rating_row.dart';

/// 음식명 입력 필드 위젯 (AI 자동완성 버튼 포함)
class FoodNameInputField extends ConsumerWidget {
  final TextEditingController controller;
  final bool isGenerating;
  final VoidCallback onAiTap;

  const FoodNameInputField({
    super.key,
    required this.controller,
    required this.isGenerating,
    required this.onAiTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final responsive = Responsive(context);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: Theme.of(context).dividerColor, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Theme.of(
              context,
            ).shadowColor.withAlpha((255 * 0.05).round()),
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        maxLength: AppConstants.maxFoodNameLength,
        autocorrect: false,
        enableSuggestions: false,
        enabled: !isGenerating,
        onChanged: (text) {
          ref.read(reviewProvider.notifier).setFoodName(text);
        },
        style: TextStyle(
          fontFamily: 'SCDream',
          fontSize: responsive.inputFontSize(),
          color: Theme.of(context).textTheme.bodyMedium?.color,
          decoration: TextDecoration.none,
        ),
        decoration: InputDecoration(
          hintText: isGenerating ? 'AI가 음식명 생성 중...' : '음식명을 입력해주세요',
          counterText: '',
          hintStyle: TextStyle(
            fontFamily: 'SCDream',
            fontSize: responsive.inputFontSize() * 0.9,
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.6),
          ),
          suffixIcon: isGenerating
              ? Padding(
                  padding: const EdgeInsets.all(14.0),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                )
              : IconButton(
                  onPressed: onAiTap,
                  tooltip: 'AI로 음식명 생성',
                  icon: Semantics(
                    label: '음식 이미지로부터 음식명 자동 추출',
                    button: true,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            color: Theme.of(context).colorScheme.onPrimary,
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'AI',
                            style: TextStyle(
                              fontFamily: 'SCDream',
                              fontSize: responsive.inputFontSize() * 0.8,
                              color: Theme.of(context).colorScheme.onPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          border: const UnderlineInputBorder(borderSide: BorderSide.none),
          focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide.none,
          ),
          enabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide.none,
          ),
          errorBorder: const UnderlineInputBorder(borderSide: BorderSide.none),
          disabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16.0,
            vertical: 16.0,
          ),
          filled: false,
        ),
      ),
    );
  }
}

/// 4개 항목 평점 입력 컨테이너
class RatingSection extends ConsumerWidget {
  const RatingSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final responsive = Responsive(context);
    final ratings = ref.watch(
      reviewProvider.select(
        (s) =>
            (s.deliveryRating, s.tasteRating, s.portionRating, s.priceRating),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: Theme.of(context).dividerColor, width: 1.0),
      ),
      child: Column(
        children: [
          RatingRow(
            label: '배달',
            rating: ratings.$1,
            onRate: (r) =>
                ref.read(reviewProvider.notifier).setDeliveryRating(r),
          ),
          SizedBox(height: responsive.verticalSpacing() * 0.02),
          RatingRow(
            label: '맛',
            rating: ratings.$2,
            onRate: (r) => ref.read(reviewProvider.notifier).setTasteRating(r),
          ),
          SizedBox(height: responsive.verticalSpacing() * 0.02),
          RatingRow(
            label: '양',
            rating: ratings.$3,
            onRate: (r) =>
                ref.read(reviewProvider.notifier).setPortionRating(r),
          ),
          SizedBox(height: responsive.verticalSpacing() * 0.02),
          RatingRow(
            label: '가격',
            rating: ratings.$4,
            onRate: (r) => ref.read(reviewProvider.notifier).setPriceRating(r),
          ),
        ],
      ),
    );
  }
}
