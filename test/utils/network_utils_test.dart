import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:review_ai/config/api_config.dart';
import 'package:review_ai/utils/network_utils.dart';

void main() {
  tearDown(NetworkUtils.resetForTesting);

  group('NetworkUtils.checkInternetConnectivity', () {
    test('probes API proxy host before google.com fallback', () async {
      final queriedHosts = <String>[];
      NetworkUtils.connectivityCheckerOverride = () async => [
        ConnectivityResult.wifi,
      ];
      NetworkUtils.lookupOverride = (host) async {
        queriedHosts.add(host);
        return [InternetAddress('1.1.1.1')];
      };

      final online = await NetworkUtils.checkInternetConnectivity();

      expect(online, isTrue);
      expect(queriedHosts, [Uri.parse(ApiConfig.proxyUrl).host]);
    });

    test(
      'falls back to google.com when proxy host DNS lookup fails transiently',
      () async {
        final queriedHosts = <String>[];
        NetworkUtils.connectivityCheckerOverride = () async => [
          ConnectivityResult.mobile,
        ];
        NetworkUtils.lookupOverride = (host) async {
          queriedHosts.add(host);
          if (host != 'google.com') {
            throw const SocketException('Temporary failure in name resolution');
          }
          return [InternetAddress('8.8.8.8')];
        };

        final online = await NetworkUtils.checkInternetConnectivity();

        expect(online, isTrue);
        expect(queriedHosts, [
          Uri.parse(ApiConfig.proxyUrl).host,
          'google.com',
        ]);
      },
    );

    test(
      'returns false when connectivity platform check hangs past timeout',
      () async {
        NetworkUtils.connectivityTimeoutOverride = const Duration(
          milliseconds: 50,
        );
        NetworkUtils.connectivityCheckerOverride = () =>
            Completer<List<ConnectivityResult>>().future;

        final online = await NetworkUtils.checkInternetConnectivity();

        expect(online, isFalse);
      },
    );

    test('returns false when all probe hosts fail lookup', () async {
      NetworkUtils.connectivityCheckerOverride = () async => [
        ConnectivityResult.wifi,
      ];
      NetworkUtils.lookupOverride = (_) async =>
          throw const SocketException('No route to host');

      final online = await NetworkUtils.checkInternetConnectivity();

      expect(online, isFalse);
    });

    test('returns false immediately when device is offline', () async {
      var lookupCalled = false;
      NetworkUtils.connectivityCheckerOverride = () async => [
        ConnectivityResult.none,
      ];
      NetworkUtils.lookupOverride = (_) async {
        lookupCalled = true;
        return [InternetAddress('1.1.1.1')];
      };

      final online = await NetworkUtils.checkInternetConnectivity();

      expect(online, isFalse);
      expect(lookupCalled, isFalse);
    });
  });
}
