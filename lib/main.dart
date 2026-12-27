import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'config/security_config.dart';
import 'core/app_initializer.dart';
import 'app.dart';

@visibleForTesting
Widget buildAppErrorWidget(FlutterErrorDetails errorDetails) {
  final detailText = kDebugMode
      ? SecurityConfig.sanitizeErrorMessage(errorDetails.exception.toString())
      : '일시적인 문제가 발생했습니다. 앱을 다시 시작해주세요.';
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Material(
      color: Colors.white,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              const Text(
                '오류가 발생했습니다',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                detailText,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() async {
  try {
    // UI 및 프레임워크 필수 초기화 (가벼운 작업)
    await AppInitializer.initializePreRun();

    // 글로벌 에러 위젯 설정 (한 번만 설정)
    ErrorWidget.builder = buildAppErrorWidget;

    runApp(const ProviderScope(child: ReviewAIApp()));
  } catch (e) {
    if (kDebugMode) {
      debugPrint(
        'Fatal initialization error: ${SecurityConfig.sanitizeErrorMessage(e.toString())}',
      );
    }
    // 최악의 경우에도 앱이 죽지 않도록 실행
    runApp(const ProviderScope(child: ReviewAIApp()));
  }
}
