import 'package:flutter/material.dart';
import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:review_ai/config/theme.dart';
import 'package:review_ai/presentation/screens/splash_screen.dart';
import 'package:review_ai/services/config_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class ReviewAIApp extends StatefulWidget {
  const ReviewAIApp({super.key});

  @override
  State<ReviewAIApp> createState() => _ReviewAIAppState();
}

class _ReviewAIAppState extends State<ReviewAIApp> {
  String _clarityProjectId = 'sy9cat27ff'; // 폴백 기본값
  late ClarityConfig _clarityConfig;

  @override
  void initState() {
    super.initState();
    _clarityConfig = ClarityConfig(
      projectId: _clarityProjectId,
      logLevel: LogLevel.None,
    );
    _loadClarityConfig();
  }

  Future<void> _loadClarityConfig() async {
    final clarityId = await ConfigService.getClarityProjectId();
    if (mounted && clarityId.isNotEmpty && clarityId != _clarityProjectId) {
      setState(() {
        _clarityProjectId = clarityId;
        _clarityConfig = ClarityConfig(
          projectId: _clarityProjectId,
          logLevel: LogLevel.None,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClarityWidget(
      app: MaterialApp(
        title: '이거 먹자!',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        locale: const Locale('ko', 'KR'),
        home: const SplashScreen(),
        navigatorKey: navigatorKey,
      ),
      clarityConfig: _clarityConfig,
    );
  }
}
