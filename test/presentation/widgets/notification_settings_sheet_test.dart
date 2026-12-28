import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/config/theme.dart';
import 'package:review_ai/data/models/food_recommendation.dart';
import 'package:review_ai/presentation/widgets/history/dialogs/recommendation_dialog_widgets.dart';
import 'package:review_ai/presentation/widgets/notification_settings_sheet.dart';
import 'package:review_ai/services/cache_service.dart';
import 'package:review_ai/services/notification_service.dart';
import 'package:review_ai/services/persistent_storage_service.dart';
import 'package:review_ai/services/user_preference_service.dart';

class _FakeCacheService implements CacheService {
  int calculateCalls = 0;

  @override
  Future<int> calculateTotalCacheSize() async {
    calculateCalls++;
    return 2 * 1024 * 1024;
  }

  @override
  String formatBytesToMB(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  Future<void> clearAllCache() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNotificationService implements NotificationService {
  bool lunchEnabled = false;
  bool dinnerEnabled = false;
  bool permissionGranted = true;
  bool requestResult = true;
  bool throwOnToggle = false;

  @override
  Future<bool> isLunchNotificationEnabled() async => lunchEnabled;

  @override
  Future<bool> isDinnerNotificationEnabled() async => dinnerEnabled;

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<bool> requestPermissions() async => requestResult;

  @override
  Future<void> toggleLunchNotification(bool enabled) async {
    if (throwOnToggle) throw Exception('schedule error');
    lunchEnabled = enabled;
  }

  @override
  Future<void> toggleDinnerNotification(bool enabled) async {
    if (throwOnToggle) throw Exception('schedule error');
    dinnerEnabled = enabled;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('알림 토글 시 캐시 디렉토리를 재스캔하지 않고 알림 상태만 갱신한다', (tester) async {
    final cache = _FakeCacheService();
    final notifications = _FakeNotificationService();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsSheet(
            notificationService: notifications,
            cacheService: cache,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(cache.calculateCalls, 1);
    expect(find.textContaining('2.0 MB'), findsOneWidget);

    final switches = find.byType(CupertinoSwitch);
    expect(switches, findsNWidgets(2));

    await tester.tap(switches.first);
    await tester.pumpAndSettle();
    expect(notifications.lunchEnabled, isTrue);
    expect(cache.calculateCalls, 1);

    await tester.tap(switches.last);
    await tester.pumpAndSettle();
    expect(notifications.dinnerEnabled, isTrue);
    expect(cache.calculateCalls, 1);
  });

  testWidgets('권한 거부 시 설정 이동 액션이 포함된 스낵바를 표시한다', (tester) async {
    final cache = _FakeCacheService();
    final notifications = _FakeNotificationService()
      ..permissionGranted = false
      ..requestResult = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsSheet(
            notificationService: notifications,
            cacheService: cache,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CupertinoSwitch).first);
    await tester.pumpAndSettle();

    expect(notifications.lunchEnabled, isFalse);
    expect(find.text('설정'), findsOneWidget);
    expect(find.textContaining('알림 권한이 필요합니다'), findsOneWidget);
  });

  testWidgets('알림 토글 실패 시 에러 스낵바를 표시하고 상태를 복구한다', (tester) async {
    final cache = _FakeCacheService();
    final notifications = _FakeNotificationService()..throwOnToggle = true;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsSheet(
            notificationService: notifications,
            cacheService: cache,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CupertinoSwitch).first);
    await tester.pumpAndSettle();

    expect(notifications.lunchEnabled, isFalse);
    expect(find.textContaining('알림 설정 변경에 실패했습니다'), findsOneWidget);
  });

  testWidgets('다크모드 NotificationTile 스위치는 ON 상태에서 대비되는 thumbColor를 사용한다', (
    tester,
  ) async {
    final cache = _FakeCacheService();
    final notifications = _FakeNotificationService()..lunchEnabled = true;
    final darkTheme = AppTheme.dark();

    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: Scaffold(
          body: SettingsSheet(
            notificationService: notifications,
            cacheService: cache,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final switches = tester
        .widgetList<CupertinoSwitch>(find.byType(CupertinoSwitch))
        .toList();
    expect(switches[0].activeTrackColor, darkTheme.colorScheme.primary);
    expect(switches[0].thumbColor, darkTheme.colorScheme.onPrimary);
    expect(switches[0].thumbColor, isNot(switches[0].activeTrackColor));
    expect(switches[1].thumbColor, Colors.white);
  });

  testWidgets('RecommendationDialogButtons는 저장 실패 시 미처리 예외 대신 오류 다이얼로그를 표시한다', (
    tester,
  ) async {
    UserPreferenceService.setStorageServiceForTesting(_FailingStorageService());
    UserPreferenceService.clearCache();
    addTearDown(UserPreferenceService.clearCache);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: Column(
            children: [
              RouletteDisplay(
                color: Color(0xFFFFF9C4),
                displayText: '김치찌개',
                isSpinning: true,
                scaleAnimation: AlwaysStoppedAnimation(1.0),
              ),
              RecommendationDialogButtons(
                recommended: FoodRecommendation(name: '김치찌개'),
                category: '한식',
              ),
            ],
          ),
        ),
      ),
    );

    final rouletteText = tester.widget<Text>(find.text('김치찌개'));
    expect(rouletteText.style?.color, isNot(AppTheme.dark().disabledColor));

    await tester.tap(find.text('다른 걸로'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('오류'), findsOneWidget);
    expect(find.textContaining('선택을 저장하지 못했습니다'), findsOneWidget);
  });

  testWidgets('좁은 화면과 큰 글꼴(1.6x)에서도 SettingsSheet가 오버플로 없이 렌더링된다', (
    tester,
  ) async {
    final cache = _FakeCacheService();
    final notifications = _FakeNotificationService();

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 480),
            textScaler: TextScaler.linear(1.6),
          ),
          child: Scaffold(
            body: SettingsSheet(
              notificationService: notifications,
              cacheService: cache,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('식사 알림'), findsOneWidget);
  });
}

class _FailingStorageService extends PersistentStorageService {
  @override
  Future<T?> getValue<T>(
    String fileName,
    String key, {
    bool throwOnError = false,
  }) async => null;

  @override
  Future<void> setValue<T>(String fileName, String key, T value) async {
    throw Exception('disk full');
  }

  @override
  Future<void> setValues(String fileName, Map<String, dynamic> updates) async {
    throw Exception('disk full');
  }
}
