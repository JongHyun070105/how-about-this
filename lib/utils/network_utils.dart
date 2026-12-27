// lib/utils/network_utils.dart
import 'dart:io';
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:review_ai/config/api_config.dart';
import 'package:review_ai/core/utils/logger_service.dart';

class NetworkUtils {
  static const Duration _connectivityCheckTimeout = Duration(seconds: 3);
  static const Duration _totalLookupBudget = Duration(seconds: 5);
  static const Duration _primaryHostTimeout = Duration(seconds: 3);
  static const String _fallbackHost = 'google.com';

  @visibleForTesting
  static bool? mockConnectivityResult;

  @visibleForTesting
  static Future<List<ConnectivityResult>> Function()?
  connectivityCheckerOverride;

  @visibleForTesting
  static Future<List<InternetAddress>> Function(String host)? lookupOverride;

  @visibleForTesting
  static Duration? connectivityTimeoutOverride;

  @visibleForTesting
  static Duration? totalLookupBudgetOverride;

  @visibleForTesting
  static List<String> get probeHosts {
    final proxyHost = Uri.tryParse(ApiConfig.proxyUrl)?.host ?? '';
    final hosts = <String>[];
    if (proxyHost.isNotEmpty) {
      hosts.add(proxyHost);
    }
    if (!hosts.contains(_fallbackHost)) {
      hosts.add(_fallbackHost);
    }
    return hosts;
  }

  @visibleForTesting
  static void resetForTesting() {
    mockConnectivityResult = null;
    connectivityCheckerOverride = null;
    lookupOverride = null;
    connectivityTimeoutOverride = null;
    totalLookupBudgetOverride = null;
  }

  @visibleForTesting
  static bool isOfflineConnectivity(List<ConnectivityResult> results) {
    return results.isEmpty ||
        results.every((r) => r == ConnectivityResult.none);
  }

  static Future<bool> checkInternetConnectivity() async {
    if (mockConnectivityResult != null) {
      return mockConnectivityResult!;
    }
    try {
      final checkFn =
          connectivityCheckerOverride ??
          () => Connectivity().checkConnectivity();
      final connectivityTimeout =
          connectivityTimeoutOverride ?? _connectivityCheckTimeout;
      final connectivityResult = await checkFn().timeout(connectivityTimeout);
      if (isOfflineConnectivity(connectivityResult)) {
        return false; // 네트워크 인터페이스 없음
      }

      final lookupFn = lookupOverride ?? InternetAddress.lookup;
      final hosts = probeHosts;
      final totalBudget = totalLookupBudgetOverride ?? _totalLookupBudget;
      final stopwatch = Stopwatch()..start();

      for (var i = 0; i < hosts.length; i++) {
        final remaining = totalBudget - stopwatch.elapsed;
        if (remaining <= Duration.zero) {
          return false;
        }
        final perHostLimit = (i == 0 && hosts.length > 1)
            ? (_primaryHostTimeout < remaining
                  ? _primaryHostTimeout
                  : remaining)
            : remaining;
        try {
          final result = await lookupFn(hosts[i]).timeout(perHostLimit);
          if (result.isNotEmpty && result[0].rawAddress.isNotEmpty) {
            return true; // 인터넷 접근 가능
          }
        } on TimeoutException catch (_) {
          // 다음 후보 호스트 시도
        } on SocketException catch (_) {
          // 다음 후보 호스트 시도
        }
      }
      return false;
    } on TimeoutException catch (_) {
      return false; // 조회 시간 초과
    } on SocketException catch (_) {
      return false; // 인터넷 접근 불가
    } catch (e) {
      LoggerService.e('Error checking internet connectivity: $e');
      return false;
    }
  }
}
