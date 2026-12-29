import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:review_ai/utils/responsive.dart';

/// 리뷰 페이지 인디케이터 위젯
class ReviewPageIndicator extends StatelessWidget {
  final PageController controller;
  final int count;
  final Responsive responsive;

  const ReviewPageIndicator({
    super.key,
    required this.controller,
    required this.count,
    required this.responsive,
  });

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();

    final indicator = Container(
      padding: EdgeInsets.all(responsive.horizontalPadding() * 0.2),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(responsive.isTablet ? 25.0 : 20.0),
      ),
      child: SmoothPageIndicator(
        controller: controller,
        count: count,
        effect: WormEffect(
          dotColor: Theme.of(context).dividerColor,
          activeDotColor: Theme.of(context).primaryColor,
          dotHeight: responsive.iconSize() * 0.5,
          dotWidth: responsive.iconSize() * 0.5,
          spacing: responsive.iconSize() * 0.4,
          radius: responsive.iconSize() * 0.5,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: controller,
      child: indicator,
      builder: (context, child) {
        final pageIndex = controller.positions.length == 1
            ? (controller.page?.round() ?? controller.initialPage)
            : controller.initialPage;
        final clampedIndex = pageIndex.clamp(0, count - 1);
        return Semantics(
          label: '총 $count개의 리뷰 중 현재 ${clampedIndex + 1}번째 리뷰',
          child: child,
        );
      },
    );
  }
}

/// 리뷰 선택 저장 버튼 위젯
class ReviewActionButton extends StatelessWidget {
  final bool isEnabled;
  final bool isLoading;
  final Responsive responsive;
  final VoidCallback onPressed;

  const ReviewActionButton({
    super.key,
    required this.isEnabled,
    this.isLoading = false,
    required this.responsive,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final disabledBackgroundColor = isDark
        ? Colors.grey.shade800
        : Colors.grey.shade700;
    final effectiveEnabled = isEnabled && !isLoading;
    final backgroundColor = effectiveEnabled
        ? theme.primaryColor
        : disabledBackgroundColor;
    final foregroundColor = effectiveEnabled
        ? theme.colorScheme.onPrimary
        : Colors.white;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: responsive.horizontalPadding() * 0.8,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: double.infinity,
          minHeight: responsive.buttonHeight(),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(
              responsive.isTablet ? 24.0 : 20.0,
            ),
            boxShadow: effectiveEnabled
                ? [
                    BoxShadow(
                      color: theme.primaryColor.withAlpha((0.3 * 255).round()),
                      blurRadius: responsive.isTablet ? 12.0 : 8.0,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Semantics(
            label: isLoading
                ? '리뷰를 저장하는 중입니다'
                : (effectiveEnabled
                      ? '선택한 리뷰를 클립보드에 복사하고 히스토리에 저장하기'
                      : '리뷰를 먼저 선택해야 저장할 수 있습니다'),
            button: true,
            enabled: effectiveEnabled,
            child: ElevatedButton(
              onPressed: effectiveEnabled ? onPressed : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: backgroundColor,
                foregroundColor: foregroundColor,
                disabledBackgroundColor: disabledBackgroundColor,
                disabledForegroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    responsive.isTablet ? 24.0 : 20.0,
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
              ),
              child: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            effectiveEnabled ? '선택한 리뷰 저장' : '리뷰를 선택하세요',
                            style: TextStyle(
                              fontFamily: 'Do Hyeon',
                              fontSize: responsive.buttonFontSize(),
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
