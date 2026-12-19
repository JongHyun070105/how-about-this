import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:review_ai/services/ai_food_insight_service.dart';
import 'package:review_ai/services/food_insight_service.dart';
import 'package:review_ai/presentation/providers/review_provider.dart';
import 'package:review_ai/presentation/widgets/history/food_insight_card_components.dart';

/// 식습관 인사이트 카드 위젯
///
/// 사용자의 식습관 요약 정보를 모노톤 UI로 표시합니다.
/// AI 인사이트를 비동기로 불러와 자연스러운 메시지를 표시합니다.
class FoodInsightCard extends StatefulWidget {
  final List<ReviewHistoryEntry> history;

  const FoodInsightCard({super.key, required this.history});

  @override
  State<FoodInsightCard> createState() => _FoodInsightCardState();
}

class _FoodInsightCardState extends State<FoodInsightCard> {
  AiInsightResult? _aiInsight;
  bool _isLoadingAi = true;
  int _requestGeneration = 0;
  Map<String, dynamic>? _cachedSummary;
  String? _cachedSummaryKey;

  @override
  void initState() {
    super.initState();
    _syncSummary(widget.history);
    if (widget.history.isNotEmpty) {
      _loadAiInsight(notifyLoading: false);
    } else {
      _isLoadingAi = false;
    }
  }

  @override
  void didUpdateWidget(covariant FoodInsightCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.history.isEmpty) {
      _requestGeneration++;
      _aiInsight = null;
      _cachedSummary = null;
      _cachedSummaryKey = null;
      _isLoadingAi = false;
      return;
    }
    final previousKey = _cachedSummaryKey;
    final nextKey = _syncSummary(widget.history);
    if (nextKey != previousKey) {
      _isLoadingAi = true;
      _loadAiInsight(notifyLoading: false);
    }
  }

  String? _syncSummary(List<ReviewHistoryEntry> history) {
    if (history.isEmpty) {
      _cachedSummary = null;
      _cachedSummaryKey = null;
      return null;
    }
    final summary = FoodInsightService.generateSummary(history);
    final keyPayload = Map<String, dynamic>.from(summary)
      ..remove('insightMessage');
    _cachedSummary = summary;
    _cachedSummaryKey = jsonEncode(keyPayload);
    return _cachedSummaryKey;
  }

  Future<void> _loadAiInsight({bool notifyLoading = true}) async {
    if (widget.history.isEmpty) return;

    final generation = ++_requestGeneration;
    if (notifyLoading && mounted) {
      setState(() => _isLoadingAi = true);
    }

    try {
      final result = await AiFoodInsightService().getInsight(widget.history);
      if (mounted && generation == _requestGeneration) {
        setState(() {
          _aiInsight = result;
          _isLoadingAi = false;
        });
      }
    } catch (_) {
      if (mounted && generation == _requestGeneration) {
        setState(() {
          _aiInsight = AiInsightResult(
            message: FoodInsightService.generateInsightMessage(widget.history),
            isAi: false,
          );
          _isLoadingAi = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.history.isEmpty) {
      return const EmptyInsightCard();
    }

    final summary =
        _cachedSummary ?? FoodInsightService.generateSummary(widget.history);
    final categoryFrequency = summary['categoryFrequency'] as Map<String, int>;
    final topFoods = summary['topFoods'] as List<Map<String, dynamic>>;
    final totalReviews = summary['totalReviews'] as int;
    final weeklyCount = summary['weeklyCount'] as int;

    // 로컬 폴백 메시지 (AI 로딩 전 또는 실패 시 사용)
    final String insightMessage = _isLoadingAi
        ? '식습관을 분석하고 있어요...'
        : (_aiInsight?.message ??
              (summary['insightMessage'] as String?) ??
              '식기록을 분석 중입니다.');
    final bool isAi = _aiInsight?.isAi ?? false;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InsightHeader(isAi: isAi && !_isLoadingAi),
          const SizedBox(height: 10),
          InsightMessage(message: insightMessage, isLoading: _isLoadingAi),
          const SizedBox(height: 10),
          StatBadgeRow(
            totalReviews: totalReviews,
            weeklyCount: weeklyCount,
            categoryFrequency: categoryFrequency,
          ),
          if (topFoods.isNotEmpty && topFoods.first['count'] as int >= 2) ...[
            const SizedBox(height: 10),
            FrequentFoodChips(topFoods: topFoods),
          ],
        ],
      ),
    );
  }
}
