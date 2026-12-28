import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/config/security_config.dart';
import 'package:review_ai/config/environment_config.dart';
import 'package:review_ai/presentation/screens/security_block_screen.dart';

void main() {
  group('SecurityConfig', () {
    group('광고 ID 관리', () {
      test('테스트 환경에서 테스트 광고 ID 반환', () {
        // 디버그 모드에서는 테스트 광고 사용
        expect(SecurityConfig.isUsingTestAds, isTrue);
      });

      test('리워드 광고 ID가 비어있지 않음', () {
        expect(SecurityConfig.rewardedAdUnitId, isNotEmpty);
      });

      test('배너 광고 ID가 비어있지 않음', () {
        expect(SecurityConfig.bannerAdUnitId, isNotEmpty);
      });

      test('테스트 광고 ID가 구글 테스트 ID 형식', () {
        expect(
          SecurityConfig.rewardedAdUnitId,
          startsWith('ca-app-pub-3940256099942544'),
        );
        expect(
          SecurityConfig.bannerAdUnitId,
          startsWith('ca-app-pub-3940256099942544'),
        );
      });
    });

    group('에러 메시지 새니타이즈', () {
      test('Google API 키, JWT, 인증 헤더, 파일 경로가 모두 마스킹됨', () {
        const fakeJwt =
            'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c';
        const fakeGoogleKey = 'AIzaSyBfNotry0ovUtyRgFhbkTGAu2KH8-RV4lU';
        const raw =
            'Failed key=$fakeGoogleKey auth=Bearer $fakeJwt kakao=KakaoAK secretkey12345 '
            'header x-goog-api-key: mysecret123456789012345 '
            'refresh_token=tok_secret_value_123456789 '
            'file=/data/user/0/com.jonghyun.reviewai_flutter/app_flutter/user_preferences.json';

        final sanitized = SecurityConfig.sanitizeErrorMessage(raw);

        expect(sanitized, isNot(contains(fakeGoogleKey)));
        expect(sanitized, isNot(contains(fakeJwt)));
        expect(sanitized, isNot(contains('secretkey12345')));
        expect(sanitized, isNot(contains('mysecret123456789012345')));
        expect(sanitized, isNot(contains('tok_secret_value_123456789')));
        expect(sanitized, isNot(contains('user_preferences.json')));
        expect(sanitized, contains('API_KEY_HIDDEN'));
        expect(sanitized, contains('TOKEN_HIDDEN'));
        expect(sanitized, contains('PATH_HIDDEN/'));
      });

      test('JSON 직렬화된 accessToken, apiKey, X-Firebase-AppCheck 값도 마스킹됨', () {
        const jsonPayload =
            '{"accessToken":"tok_abc_123","refreshToken":"ref_xyz_456",'
            '"apiKey":"secret_key_789","X-Firebase-AppCheck":"hdr_appcheck_999"}';

        final sanitized = SecurityConfig.sanitizeErrorMessage(jsonPayload);

        expect(sanitized, isNot(contains('tok_abc_123')));
        expect(sanitized, isNot(contains('ref_xyz_456')));
        expect(sanitized, isNot(contains('secret_key_789')));
        expect(sanitized, isNot(contains('hdr_appcheck_999')));
        expect(sanitized, contains('API_KEY_HIDDEN'));
        expect(sanitized, contains('TOKEN_HIDDEN'));
      });
    });

    group('보안 검사', () {
      test('디버거 감지가 디버그 모드에서 true 반환', () {
        expect(SecurityConfig.detectDebugger(), isTrue);
      });

      test('앱 무결성 검증이 true 반환', () async {
        final result = await SecurityConfig.verifyAppIntegrity();
        expect(result, isTrue);
      });

      test('루팅/탈옥 감지가 디버그 모드에서 false 반환 (비활성화)', () async {
        // 디버그 모드에서는 의도적으로 비활성화
        final result = await SecurityConfig.detectRootingOrJailbreak();
        expect(result, isFalse);
      });

      test('에뮬레이터 감지가 바인딩 미초기화 환경에서 false 반환', () async {
        final result = await SecurityConfig.detectEmulator();
        expect(result, isFalse);
      });
    });
  });

  group('SecurityInitializer', () {
    test('초기화가 에러 없이 완료', () async {
      await SecurityInitializer.initialize();
    });

    test('런타임 보안 체크가 결과 반환', () async {
      final result = await SecurityInitializer.performRuntimeSecurityCheck();

      expect(result, isA<SecurityCheckResult>());
      expect(result.isAppIntegrityValid, isTrue);
      // 디버그 모드에서는 루팅 체크 비활성화
      expect(result.isRootedOrJailbroken, isFalse);
      // 디버그 모드에서는 디버거 감지됨
      expect(result.isDebuggerAttached, isTrue);
      expect(result.isEmulator, isFalse);
      expect(result.error, isNull);
    });

    test('개발 환경에서 디버거 연결돼도 보안 상태 true', () async {
      // 개발 환경에서는 디버거가 연결되어 있어도 isSecure가 true
      expect(EnvironmentConfig.isDevelopment, isTrue);

      final result = await SecurityInitializer.performRuntimeSecurityCheck();

      // 개발 환경 보안 판단: !rooted && appIntegrity
      expect(result.isSecure, isTrue);
    });

    testWidgets('런타임 보안 검사 예외로 isSecure가 false여도 SecurityBlockScreen으로 이동한다', (
      tester,
    ) async {
      BuildContext? capturedContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              capturedContext = context;
              return const Scaffold(body: Text('Splash'));
            },
          ),
        ),
      );

      final result = SecurityCheckResult()
        ..isSecure = false
        ..error = 'unexpected platform error';

      await SecurityInitializer.handleSecurityThreat(capturedContext!, result);
      await tester.pumpAndSettle();

      expect(find.byType(SecurityBlockScreen), findsOneWidget);
      expect(find.textContaining('보안 검증 중 오류가 발생했습니다'), findsOneWidget);
    });
  });
}
