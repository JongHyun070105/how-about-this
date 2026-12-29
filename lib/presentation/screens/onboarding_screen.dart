import 'dart:async';
import 'package:flutter/material.dart';
import 'package:review_ai/core/utils/logger_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:review_ai/presentation/screens/today_recommendation_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isCompleting = false;

  final List<OnboardingData> _onboardingData = [
    OnboardingData(
      icon: Icons.auto_awesome,
      title: 'AI 리뷰 작성 가이드',
      description: '사진과 별점만 넣으면\nAI가 맛깔나는 리뷰를 3개나 작성해드려요!',
    ),
    OnboardingData(
      icon: Icons.restaurant_menu,
      title: '메뉴 추천',
      description: '비 오는 날엔 뭐 먹지?\nAI가 상황에 맞는 메뉴를 추천해 드려요!',
    ),
    OnboardingData(
      icon: Icons.content_copy,
      title: '편리한 복사 및 연동',
      description: '마음에 드는 리뷰를 복사하고,\n배달 앱으로 바로 넘어가 보세요.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    if (_isCompleting) return;
    setState(() => _isCompleting = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasSeenOnboarding', true);

      if (!mounted) return;
      unawaited(
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const TodayRecommendationScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
            transitionDuration: const Duration(milliseconds: 500),
          ),
        ),
      );
    } catch (e, stack) {
      LoggerService.e('Failed to persist onboarding completion', e, stack);
      if (mounted) {
        setState(() => _isCompleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('설정을 저장하지 못했습니다. 다시 시도해주세요.'),
            duration: Duration(seconds: 2),
          ),
        );
      } else {
        _isCompleting = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryContentColor = isDark
        ? theme.colorScheme.onSurface
        : Colors.black;
    final secondaryContentColor = isDark
        ? theme.colorScheme.onSurface.withValues(alpha: 0.78)
        : Colors.black87;
    final buttonBackgroundColor = isDark
        ? theme.colorScheme.primary
        : Colors.black;
    final buttonForegroundColor = isDark
        ? theme.colorScheme.onPrimary
        : Colors.white;
    final activeDotColor = isDark ? theme.colorScheme.primary : Colors.black;
    final dotColor = primaryContentColor.withValues(alpha: 0.26);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                itemCount: _onboardingData.length,
                itemBuilder: (context, index) {
                  return _buildPage(
                    _onboardingData[index],
                    primaryColor: primaryContentColor,
                    secondaryColor: secondaryContentColor,
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                children: [
                  SmoothPageIndicator(
                    controller: _pageController,
                    count: _onboardingData.length,
                    effect: ExpandingDotsEffect(
                      activeDotColor: activeDotColor,
                      dotColor: dotColor,
                      dotHeight: 8,
                      dotWidth: 8,
                      expansionFactor: 3,
                    ),
                  ),
                  const SizedBox(height: 32),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: double.infinity,
                      minHeight: 56,
                    ),
                    child: ElevatedButton(
                      onPressed: _isCompleting
                          ? null
                          : () {
                              if (_currentPage == _onboardingData.length - 1) {
                                _completeOnboarding();
                              } else {
                                _pageController.nextPage(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                );
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: buttonBackgroundColor,
                        foregroundColor: buttonForegroundColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: _isCompleting
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: buttonForegroundColor,
                              ),
                            )
                          : Text(
                              _currentPage == _onboardingData.length - 1
                                  ? '시작하기'
                                  : '다음',
                              style: const TextStyle(
                                fontSize: 18,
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
        ),
      ),
    );
  }

  Widget _buildPage(
    OnboardingData data, {
    required Color primaryColor,
    required Color secondaryColor,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(40.0),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 80.0).clamp(
                0.0,
                double.infinity,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(data.icon, size: 120, color: primaryColor),
                const SizedBox(height: 64),
                Text(
                  data.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: primaryColor,
                    fontFamily: 'SCDream',
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  data.description,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    color: secondaryColor,
                    height: 1.5,
                    fontFamily: 'SCDream',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class OnboardingData {
  final IconData icon;
  final String title;
  final String description;

  OnboardingData({
    required this.icon,
    required this.title,
    required this.description,
  });
}
