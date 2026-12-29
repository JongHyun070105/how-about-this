import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:review_ai/presentation/widgets/common/app_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/widgets/review/rating_row.dart';
import 'package:review_ai/services/food_insight_service.dart';

class HistoryCard extends ConsumerWidget {
  final ReviewHistoryEntry entry;

  const HistoryCard({super.key, required this.entry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return RepaintBoundary(
      child: Card(
        elevation: 0,
        color: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
        ),
        margin: EdgeInsets.only(bottom: screenHeight * 0.02),
        child: Padding(
          padding: EdgeInsets.all(screenWidth * 0.04),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 음식명
              Text(
                entry.foodName.isNotEmpty ? entry.foodName : '음식명 없음',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Do Hyeon',
                  fontSize: screenWidth * 0.05,
                ),
              ),
              SizedBox(height: screenHeight * 0.008),
              // 태그 영역 (카테고리 + 리뷰 스타일 통합)
              Wrap(
                spacing: screenWidth * 0.015,
                runSpacing: screenHeight * 0.005,
                children: [
                  if (entry.category.isNotEmpty)
                    () {
                      final chipBgColor =
                          FoodInsightService.categoryColors[entry.category] ??
                          Theme.of(context).chipTheme.backgroundColor ??
                          Theme.of(context).colorScheme.surfaceContainerHighest;
                      final chipFgColor =
                          ThemeData.estimateBrightnessForColor(chipBgColor) ==
                              Brightness.dark
                          ? Colors.white
                          : Colors.black87;
                      return _buildTagChip(
                        '${FoodInsightService.categoryEmojis[entry.category] ?? '🍽️'} ${entry.category}',
                        chipBgColor,
                        chipFgColor,
                        screenWidth,
                      );
                    }(),
                  if (entry.reviewStyle.isNotEmpty)
                    _buildTagChip(
                      entry.reviewStyle,
                      Theme.of(
                        context,
                      ).colorScheme.secondary.withValues(alpha: 0.1),
                      Theme.of(context).brightness == Brightness.dark
                          ? Theme.of(context).colorScheme.secondary
                          : Colors.blue.shade800,
                      screenWidth,
                    ),
                ],
              ),
              SizedBox(height: screenHeight * 0.015),
              // 별점 정보
              Container(
                padding: EdgeInsets.all(screenWidth * 0.03),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[850]
                      : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(screenWidth * 0.02),
                ),
                child: Column(
                  children: [
                    RatingRow(
                      label: '배달',
                      rating: entry.deliveryRating,
                      iconSize: screenWidth * 0.05,
                    ),
                    SizedBox(height: screenHeight * 0.005),
                    RatingRow(
                      label: '맛',
                      rating: entry.tasteRating,
                      iconSize: screenWidth * 0.05,
                    ),
                    SizedBox(height: screenHeight * 0.005),
                    RatingRow(
                      label: '양',
                      rating: entry.portionRating,
                      iconSize: screenWidth * 0.05,
                    ),
                    SizedBox(height: screenHeight * 0.005),
                    RatingRow(
                      label: '가격',
                      rating: entry.priceRating,
                      iconSize: screenWidth * 0.05,
                    ),
                  ],
                ),
              ),
              SizedBox(height: screenHeight * 0.02),
              // AI 생성 리뷰 섹션 헤더
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'AI 생성 리뷰',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Do Hyeon',
                      fontSize: screenWidth * 0.04,
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: '리뷰 삭제',
                        icon: Icon(
                          Icons.delete_outline,
                          color: Theme.of(context).colorScheme.error,
                          size: screenWidth * 0.05,
                        ),
                        onPressed: () {
                          final historyNotifier = ref.read(
                            reviewHistoryProvider.notifier,
                          );
                          showCupertinoDialog(
                            context: context,
                            builder: (BuildContext ctx) {
                              return CupertinoAlertDialog(
                                title: const Text(
                                  '리뷰 삭제',
                                  style: TextStyle(
                                    fontFamily: 'Do Hyeon',
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                content: const Text(
                                  '이 리뷰를 삭제하시겠습니까?',
                                  style: TextStyle(fontFamily: 'Do Hyeon'),
                                ),
                                actions: [
                                  CupertinoDialogAction(
                                    onPressed: () {
                                      Navigator.of(ctx).pop();
                                    },
                                    child: const Text(
                                      '취소',
                                      style: TextStyle(fontFamily: 'Do Hyeon'),
                                    ),
                                  ),
                                  CupertinoDialogAction(
                                    onPressed: () {
                                      historyNotifier.deleteReview(
                                        entry.createdAt,
                                      );
                                      Navigator.of(ctx).pop();
                                    },
                                    isDestructiveAction: true,
                                    child: const Text(
                                      '삭제',
                                      style: TextStyle(fontFamily: 'Do Hyeon'),
                                    ),
                                  ),
                                ],
                              );
                            },
                          );
                        },
                      ),
                      IconButton(
                        tooltip: '리뷰 복사',
                        icon: Icon(
                          Icons.copy,
                          color: Theme.of(context).colorScheme.secondary,
                          size: screenWidth * 0.05,
                        ),
                        onPressed: () {
                          final allReviewsText = entry.generatedReviews.join(
                            '\n\n',
                          );
                          Clipboard.setData(
                            ClipboardData(text: allReviewsText),
                          );
                          showAppDialog(
                            context,
                            title: '알림',
                            message: '모든 AI 생성 리뷰가 클립보드에 복사되었습니다.',
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: screenHeight * 0.01),
              // 생성된 리뷰들
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(screenWidth * 0.03),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[850]
                      : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: entry.generatedReviews.asMap().entries.map((e) {
                    final isLast = e.key == entry.generatedReviews.length - 1;
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: isLast ? 0 : screenHeight * 0.015,
                      ),
                      child: Text(
                        e.value,
                        style: textTheme.bodyMedium?.copyWith(
                          height: 1.4,
                          fontFamily: 'Do Hyeon',
                          fontSize: screenWidth * 0.035,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTagChip(
    String label,
    Color backgroundColor,
    Color textColor,
    double screenWidth,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.02,
        vertical: screenWidth * 0.008,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(screenWidth * 0.03),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Do Hyeon',
          fontSize: screenWidth * 0.028,
          color: textColor,
        ),
      ),
    );
  }
}
