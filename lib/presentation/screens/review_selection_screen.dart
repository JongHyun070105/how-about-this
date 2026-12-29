import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/widgets/common/app_dialogs.dart';
import 'package:review_ai/presentation/widgets/review_selection/edit_review_dialog.dart';
import 'package:review_ai/presentation/widgets/review_selection/review_card_widget.dart';
import 'package:review_ai/presentation/widgets/review_selection/review_selection_widgets.dart';
import 'package:review_ai/services/food_insight_service.dart';
import 'package:review_ai/utils/responsive.dart';

class ReviewSelectionScreen extends ConsumerStatefulWidget {
  const ReviewSelectionScreen({super.key});

  @override
  ConsumerState<ReviewSelectionScreen> createState() =>
      _ReviewSelectionScreenState();
}

class _ReviewSelectionScreenState extends ConsumerState<ReviewSelectionScreen> {
  final PageController _pageController = PageController();
  int? selectedReviewIndex;
  List<String> _cachedReviews = [];
  bool _isSaving = false;
  bool _isExitDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _cachedReviews = List<String>.from(
      ref.read(reviewProvider).generatedReviews,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final responsive = Responsive(context);
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: _cachedReviews.isEmpty && !_isSaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSaving) {
          unawaited(_confirmDiscardAndPop());
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: _buildAppBar(context, responsive, textTheme),
        body: _cachedReviews.isEmpty
            ? _buildEmptyState(context, responsive, textTheme)
            : _buildContent(context, responsive, textTheme),
      ),
    );
  }

  Future<void> _handleBackPressed() async {
    if (_isSaving) return;
    if (_cachedReviews.isEmpty) {
      if (mounted) {
        Navigator.of(context).pop();
      }
      return;
    }
    await _confirmDiscardAndPop();
  }

  Future<void> _confirmDiscardAndPop() async {
    if (_isExitDialogOpen || !mounted) return;
    _isExitDialogOpen = true;
    try {
      final shouldExit = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('작성 화면으로 돌아갈까요?'),
          content: const Text('생성된 리뷰를 저장하지 않고 나가면 현재 리뷰 목록은 사라집니다.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('계속 보기'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('나가기'),
            ),
          ],
        ),
      );
      if (shouldExit == true && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      _isExitDialogOpen = false;
    }
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    Responsive responsive,
    TextTheme textTheme,
  ) {
    return AppBar(
      backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      elevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: '뒤로 가기',
        onPressed: _isSaving ? null : _handleBackPressed,
      ),
      title: Semantics(
        header: true,
        label: '마음에 드는 리뷰 선택하기',
        child: Text(
          '리뷰 AI',
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            fontSize: responsive.appBarFontSize(),
            fontFamily: 'Do Hyeon',
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    Responsive responsive,
    TextTheme textTheme,
  ) {
    return SafeArea(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: responsive.iconSize() * 2,
              color: Colors.grey[400],
            ),
            SizedBox(height: responsive.verticalSpacing()),
            Text(
              '생성된 리뷰가 없습니다.',
              style: textTheme.titleMedium?.copyWith(
                color: Colors.grey[600],
                fontFamily: 'Do Hyeon',
              ),
            ),
            SizedBox(height: responsive.verticalSpacing()),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                '뒤로 가기',
                style: TextStyle(fontFamily: 'Do Hyeon'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    Responsive responsive,
    TextTheme textTheme,
  ) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: responsive.horizontalPadding() * 0.8,
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: responsive.verticalSpacing() * 2),
          child: Column(
            children: [
              SizedBox(height: responsive.verticalSpacing() * 2),
              _buildTitleSection(context, responsive, textTheme),
              SizedBox(height: responsive.verticalSpacing() * 2),
              Expanded(
                flex: responsive.isTablet ? 6 : 5,
                child: _buildPageView(responsive, textTheme),
              ),
              SizedBox(height: responsive.verticalSpacing()),
              ReviewPageIndicator(
                controller: _pageController,
                count: _cachedReviews.length,
                responsive: responsive,
              ),
              SizedBox(height: responsive.verticalSpacing() * 2.5),
              ReviewActionButton(
                isEnabled: selectedReviewIndex != null && !_isSaving,
                isLoading: _isSaving,
                responsive: responsive,
                onPressed: () => _saveSelectedReview(context, responsive),
              ),
              SizedBox(height: responsive.verticalSpacing()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTitleSection(
    BuildContext context,
    Responsive responsive,
    TextTheme textTheme,
  ) {
    return Container(
      alignment: Alignment.center,
      child: Column(
        children: [
          Semantics(
            header: true,
            child: Text(
              '마음에 드는 리뷰 하나를 선택하세요',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                fontFamily: 'Do Hyeon',
                fontSize: responsive.titleFontSize(),
                color: textTheme.titleLarge?.color,
              ),
            ),
          ),
          SizedBox(height: responsive.verticalSpacing() * 0.5),
          Text(
            '리뷰를 탭하여 선택할 수 있습니다',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).textTheme.bodyMedium?.color,
              fontFamily: 'Do Hyeon',
              fontSize: responsive.subtitleFontSize(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageView(Responsive responsive, TextTheme textTheme) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(responsive.isTablet ? 16.0 : 12.0),
      ),
      child: PageView.builder(
        controller: _pageController,
        itemCount: _cachedReviews.length,
        itemBuilder: (context, index) {
          final isSelected = selectedReviewIndex == index;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: EdgeInsets.symmetric(
              horizontal: responsive.isSmallScreen ? 6.0 : 10.0,
              vertical: 8.0,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                responsive.isTablet ? 16.0 : 12.0,
              ),
            ),
            child: ReviewCardWidget(
              review: _cachedReviews[index],
              isSelected: isSelected,
              responsive: responsive,
              textTheme: textTheme,
              onTap: () {
                if (_isSaving) return;
                setState(() {
                  unawaited(HapticFeedback.lightImpact());
                  selectedReviewIndex = isSelected ? null : index;
                });
              },
              onEdit: () {
                if (_isSaving) return;
                _showEditReviewDialog(context, index, _cachedReviews[index]);
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _saveSelectedReview(
    BuildContext context,
    Responsive responsive,
  ) async {
    if (selectedReviewIndex == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final reviewState = ref.read(reviewProvider);
      final selectedReviewText = _cachedReviews[selectedReviewIndex!];
      final foodName = reviewState.foodName.isEmpty
          ? '이름 없음'
          : reviewState.foodName;
      String category = reviewState.category;
      if (category.isEmpty || category == '기타') {
        category = await FoodInsightService.inferCategory(foodName);
      }
      if (!mounted) return;

      final newEntry = ReviewHistoryEntry(
        foodName: foodName,
        imagePath: reviewState.image?.path,
        deliveryRating: reviewState.deliveryRating,
        tasteRating: reviewState.tasteRating,
        portionRating: reviewState.portionRating,
        priceRating: reviewState.priceRating,
        reviewStyle: reviewState.selectedReviewStyle,
        emphasis: reviewState.emphasis.isEmpty ? null : reviewState.emphasis,
        category: category,
        generatedReviews: [selectedReviewText],
      );

      await ref.read(reviewHistoryProvider.notifier).addReview(newEntry);
      await Clipboard.setData(ClipboardData(text: selectedReviewText));
      unawaited(HapticFeedback.mediumImpact());

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('클립보드 복사 및 히스토리에 저장되었습니다.'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.0),
          ),
        ),
      );

      await Future.delayed(const Duration(milliseconds: 500));
      if (!context.mounted) return;
      ref.read(reviewProvider.notifier).reset();
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!context.mounted) return;
      showAppDialog(
        context,
        title: '오류',
        message: '저장 중 오류가 발생했습니다. 다시 시도해주세요.',
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showEditReviewDialog(
    BuildContext context,
    int index,
    String currentReview,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) =>
          EditReviewDialog(index: index, currentReview: currentReview),
    ).then((_) {
      if (!mounted) return;
      final reviewState = ref.read(reviewProvider);
      if (reviewState.generatedReviews.isNotEmpty &&
          index < reviewState.generatedReviews.length) {
        setState(() {
          _cachedReviews[index] = reviewState.generatedReviews[index];
        });
      }
    });
  }
}
